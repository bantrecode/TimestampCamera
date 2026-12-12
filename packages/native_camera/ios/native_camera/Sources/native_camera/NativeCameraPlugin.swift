import AVFoundation
import CoreImage
import Flutter
import ImageIO
import UIKit

/// AVFoundation implementation of the native_camera API.
///
/// NOTE: written on Windows, not yet compiled. See docs/TESTING.md for the
/// macOS checklist.
public class NativeCameraPlugin: NSObject, FlutterPlugin, FlutterTexture, FlutterStreamHandler,
    AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate, AVCaptureFileOutputRecordingDelegate
{
    private let registrar: FlutterPluginRegistrar
    private var eventSink: FlutterEventSink?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "native_camera.session")
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private var device: AVCaptureDevice?
    private var input: AVCaptureDeviceInput?

    private var textureId: Int64 = -1
    private let pixelLock = NSLock()
    private var latestPixelBuffer: CVPixelBuffer?
    private var previewSize = CGSize.zero

    private var maxQuality = true
    private var flashMode = "off"
    private var captureResult: FlutterResult?
    private var captureOptions: [String: Any] = [:]
    private var captureURL: URL?

    // Video
    private let movieOutput = AVCaptureMovieFileOutput()
    private var audioInput: AVCaptureDeviceInput?
    private var videoMode = false
    private var recordResult: FlutterResult?

    /// Output frame ratio (width:height, upright). Photos are center-cropped to it
    /// after capture; videos after recording. 3:4 is the full still frame.
    private var aspectW = 3
    private var aspectH = 4
    private var aspectRatio: CGFloat { CGFloat(aspectW) / CGFloat(aspectH) }

    /// Largest even-sized centered rect of ratio [aspectRatio] inside [size], or nil
    /// when [size] already has (nearly) that ratio.
    private func centerCrop(of size: CGSize) -> CGRect? {
        guard size.width > 0, size.height > 0 else { return nil }
        // Held sideways (upright image wider than tall) the result is the wide form
        // of the ratio, so 16:9 stays 16:9 and 3:4 becomes 4:3.
        let r = size.width > size.height ? max(aspectRatio, 1 / aspectRatio) : aspectRatio
        if abs(size.width / size.height - r) < 0.002 { return nil }
        var w = size.width, h = size.height
        if w / h > r { w = h * r } else { h = w / r }
        w = floor(w / 2) * 2
        h = floor(h / 2) * 2
        return CGRect(x: floor((size.width - w) / 4) * 2, y: floor((size.height - h) / 4) * 2, width: w, height: h)
    }

    /// Re-encodes the photo at [url] cropped to the chosen ratio, keeping metadata.
    private func cropPhoto(at url: URL) throws {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              var props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
        else { return }
        // applyOrientationProperty gives an upright image, so the crop is in display space.
        guard let ci = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]),
              let rect = centerCrop(of: ci.extent.size)
        else { return }
        let cropped = ci.cropped(to: rect.offsetBy(dx: ci.extent.minX, dy: ci.extent.minY))
        let context = CIContext(options: [.cacheIntermediates: false])
        guard let cg = context.createCGImage(cropped, from: cropped.extent) else {
            throw NSError(domain: "native_camera", code: 1, userInfo: [NSLocalizedDescriptionKey: "crop_failed"])
        }
        // Pixels are now upright; drop size/orientation entries that no longer apply.
        props[kCGImagePropertyOrientation] = 1
        props[kCGImagePropertyPixelWidth] = nil
        props[kCGImagePropertyPixelHeight] = nil
        if var tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            tiff[kCGImagePropertyTIFFOrientation] = 1
            props[kCGImagePropertyTIFFDictionary] = tiff
        }
        let isHeic = url.pathExtension.lowercased() == "heic"
        props[kCGImageDestinationLossyCompressionQuality] = 0.97
        let tmp = url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + "." + url.pathExtension)
        guard let dest = CGImageDestinationCreateWithURL(tmp as CFURL, (isHeic ? "public.heic" : "public.jpeg") as CFString, 1, nil) else {
            throw NSError(domain: "native_camera", code: 2, userInfo: [NSLocalizedDescriptionKey: "crop_failed"])
        }
        CGImageDestinationAddImage(dest, cg, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
            try? FileManager.default.removeItem(at: tmp)
            throw NSError(domain: "native_camera", code: 3, userInfo: [NSLocalizedDescriptionKey: "crop_failed"])
        }
        try FileManager.default.removeItem(at: url)
        try FileManager.default.moveItem(at: tmp, to: url)
    }

    /// Crops a recorded video to the chosen ratio (re-encode). Calls [done] with the
    /// file to use: the cropped one on success, the untouched original otherwise.
    private func cropVideo(at url: URL, done: @escaping (URL) -> Void) {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else { done(url); return }
        let t = track.preferredTransform
        let upright = CGRect(origin: .zero, size: track.naturalSize).applying(t)
        guard let rect = centerCrop(of: upright.size) else { done(url); return }
        let comp = AVMutableVideoComposition()
        comp.renderSize = rect.size
        let fps = track.nominalFrameRate > 0 ? Int32(track.nominalFrameRate.rounded()) : 30
        comp.frameDuration = CMTime(value: 1, timescale: fps)
        let inst = AVMutableVideoCompositionInstruction()
        inst.timeRange = CMTimeRange(start: .zero, duration: asset.duration)
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(
            t.concatenating(CGAffineTransform(translationX: -(upright.minX + rect.minX), y: -(upright.minY + rect.minY))),
            at: .zero)
        inst.layerInstructions = [layer]
        comp.instructions = [inst]
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else { done(url); return }
        let tmp = url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".mp4")
        export.outputURL = tmp
        export.outputFileType = .mp4
        export.videoComposition = comp
        export.shouldOptimizeForNetworkUse = false
        export.exportAsynchronously {
            if export.status == .completed {
                try? FileManager.default.removeItem(at: url)
                let final = url.deletingPathExtension().appendingPathExtension("mp4")
                if (try? FileManager.default.moveItem(at: tmp, to: final)) != nil {
                    done(final)
                    return
                }
            }
            try? FileManager.default.removeItem(at: tmp)
            done(url)
        }
    }

    init(registrar: FlutterPluginRegistrar) {
        self.registrar = registrar
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "native_camera", binaryMessenger: registrar.messenger())
        let events = FlutterEventChannel(name: "native_camera/state", binaryMessenger: registrar.messenger())
        let instance = NativeCameraPlugin(registrar: registrar)
        registrar.addMethodCallDelegate(instance, channel: channel)
        events.setStreamHandler(instance)
    }

    // MARK: Stream handler

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    // MARK: Method calls

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "getAvailableLenses": result(lenses())
        case "createPreview": createPreview(args, result)
        case "setLens":
            switchDevice(id: args["lensId"] as? String ?? "") { result(nil) }
        case "setFlashMode":
            flashMode = args["mode"] as? String ?? "off"
            applyTorch()
            publishState()
            result(nil)
        case "setZoom":
            setZoom(args["zoom"] as? Double ?? 1)
            result(nil)
        case "focusAt":
            focusAt(x: args["x"] as? Double ?? 0.5, y: args["y"] as? Double ?? 0.5)
            result(nil)
        case "lockFocusExposure":
            lock(args["locked"] as? Bool ?? false)
            result(nil)
        case "setExposure":
            setExposure(args["ev"] as? Double ?? 0)
            result(nil)
        case "capture": capture(args, result)
        case "applyWatermark": applyWatermark(args, result)
        case "setMode": setMode(args["mode"] as? String ?? "photo", result)
        case "setAspect":
            aspectW = max(1, args["w"] as? Int ?? 3)
            aspectH = max(1, args["h"] as? Int ?? 4)
            result(nil)
        case "startRecording": startRecording(args, result)
        case "stopRecording": stopRecording(result)
        case "applyVideoWatermark": applyVideoWatermark(args, result)
        case "videoThumbnail": videoThumbnail(args, result)
        case "dispose":
            dispose()
            result(nil)
        default: result(FlutterMethodNotImplemented)
        }
    }

    // MARK: Lenses

    private func backDiscovery() -> AVCaptureDevice.DiscoverySession {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [
                .builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera,
                .builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera,
            ],
            mediaType: .video, position: .back)
    }

    /// Virtual devices (triple / dual) give smooth lens switching through zoom.
    private func preferredBack() -> AVCaptureDevice? {
        for type in [AVCaptureDevice.DeviceType.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera] {
            if let d = AVCaptureDevice.default(type, for: .video, position: .back) { return d }
        }
        return nil
    }

    /// Zoom factor that corresponds to "1x" on the main wide lens.
    private func zoomBase(_ d: AVCaptureDevice) -> CGFloat {
        let hasUltraWide = d.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera }
        if hasUltraWide, let first = d.virtualDeviceSwitchOverVideoZoomFactors.first {
            return CGFloat(truncating: first)
        }
        return 1
    }

    private func dims(_ d: AVCaptureDevice) -> CMVideoDimensions {
        d.activeFormat.supportedMaxPhotoDimensions.max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) })
            ?? d.activeFormat.formatDescription.dimensions
    }

    private func lenses() -> [[String: Any]] {
        var out: [[String: Any]] = []
        if let back = preferredBack() {
            let m = dims(back)
            out.append(["id": back.uniqueID, "kind": "main", "facing": "back",
                        "maxWidth": Int(m.width), "maxHeight": Int(m.height), "zoomRatio": 1.0])
        }
        if let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) {
            let m = dims(front)
            out.append(["id": front.uniqueID, "kind": "front", "facing": "front",
                        "maxWidth": Int(m.width), "maxHeight": Int(m.height), "zoomRatio": 1.0])
        }
        return out
    }

    // MARK: Session

    private func createPreview(_ args: [String: Any], _ result: @escaping FlutterResult) {
        maxQuality = (args["quality"] as? String ?? "max") == "max"
        AVCaptureDevice.requestAccess(for: .video) { granted in
            guard granted else {
                result(FlutterError(code: "permission", message: "Camera permission denied", details: nil))
                return
            }
            self.sessionQueue.async {
                let wanted = args["lensId"] as? String
                let dev = (wanted.flatMap { AVCaptureDevice(uniqueID: $0) }) ?? self.preferredBack()
                guard let dev = dev, let input = try? AVCaptureDeviceInput(device: dev) else {
                    result(FlutterError(code: "no_camera", message: "No camera available", details: nil))
                    return
                }
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo
                self.session.inputs.forEach { self.session.removeInput($0) }
                if self.session.canAddInput(input) { self.session.addInput(input) }
                if self.session.outputs.isEmpty {
                    self.videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                    self.videoOutput.alwaysDiscardsLateVideoFrames = true
                    self.videoOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "native_camera.frames"))
                    if self.session.canAddOutput(self.videoOutput) { self.session.addOutput(self.videoOutput) }
                    if self.session.canAddOutput(self.photoOutput) { self.session.addOutput(self.photoOutput) }
                }
                self.device = dev
                self.input = input
                self.configureConnections()
                self.configurePhotoOutput(dev)
                self.session.commitConfiguration()
                if !self.session.isRunning { self.session.startRunning() }
                if self.textureId < 0 {
                    self.textureId = self.registrar.textures().register(self)
                }
                DispatchQueue.main.async {
                    self.publishState()
                    result(Int(self.textureId))
                }
            }
        }
    }

    private func configureConnections() {
        guard let conn = videoOutput.connection(with: .video) else { return }
        if conn.isVideoRotationAngleSupported(90) { conn.videoRotationAngle = 90 }
        // Mirror the front camera in the preview buffer so Dart needs no flip.
        if conn.isVideoMirroringSupported { conn.isVideoMirrored = (device?.position == .front) }
    }

    private func configurePhotoOutput(_ dev: AVCaptureDevice) {
        if let best = dev.activeFormat.supportedMaxPhotoDimensions.max(by: {
            Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height)
        }) {
            photoOutput.maxPhotoDimensions = best
        }
        photoOutput.maxPhotoQualityPrioritization = .quality
    }

    private func switchDevice(id: String, done: @escaping () -> Void) {
        sessionQueue.async {
            if let dev = AVCaptureDevice(uniqueID: id), let input = try? AVCaptureDeviceInput(device: dev) {
                self.session.beginConfiguration()
                // Replace only the camera input; the microphone input (video mode) stays.
                if let old = self.input { self.session.removeInput(old) }
                if self.session.canAddInput(input) { self.session.addInput(input) }
                self.device = dev
                self.input = input
                self.configureConnections()
                self.configurePhotoOutput(dev)
                self.session.commitConfiguration()
            }
            DispatchQueue.main.async {
                self.publishState()
                done()
            }
        }
    }

    private func dispose() {
        if movieOutput.isRecording { movieOutput.stopRecording() }
        sessionQueue.async {
            self.session.stopRunning()
            self.session.inputs.forEach { self.session.removeInput($0) }
            // The next createPreview always starts in photo mode.
            self.session.removeOutput(self.movieOutput)
            self.audioInput = nil
            self.videoMode = false
        }
        if textureId >= 0 {
            registrar.textures().unregisterTexture(textureId)
            textureId = -1
        }
    }

    // MARK: FlutterTexture + frames

    public func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        pixelLock.lock()
        defer { pixelLock.unlock() }
        guard let b = latestPixelBuffer else { return nil }
        return Unmanaged.passRetained(b)
    }

    public func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let size = CGSize(width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer))
        pixelLock.lock()
        latestPixelBuffer = buffer
        let changed = size != previewSize
        previewSize = size
        pixelLock.unlock()
        registrar.textures().textureFrameAvailable(textureId)
        if changed { DispatchQueue.main.async { self.publishState() } }
    }

    // MARK: Controls

    private func publishState() {
        guard let d = device else { return }
        let base = zoomBase(d)
        eventSink?([
            "isReady": true,
            "zoom": Double(d.videoZoomFactor / base),
            "minZoom": Double(d.minAvailableVideoZoomFactor / base),
            "maxZoom": Double(min(d.maxAvailableVideoZoomFactor, 10 * base) / base),
            "flash": flashMode,
            "activeLensId": d.uniqueID,
            "textureId": Int(textureId),
            "previewWidth": Int(previewSize.width),
            "previewHeight": Int(previewSize.height),
            "rotationDegrees": 0,
            "mirrored": false,
            "minEv": Double(d.minExposureTargetBias),
            "maxEv": Double(d.maxExposureTargetBias),
            "extensionActive": false,
        ])
    }

    private func withDevice(_ body: (AVCaptureDevice) -> Void) {
        guard let d = device else { return }
        do {
            try d.lockForConfiguration()
            body(d)
            d.unlockForConfiguration()
        } catch {}
    }

    private func applyTorch() {
        withDevice { d in
            guard d.hasTorch else { return }
            d.torchMode = flashMode == "torch" ? .on : .off
        }
    }

    private func setZoom(_ zoom: Double) {
        withDevice { d in
            let base = zoomBase(d)
            let target = CGFloat(zoom) * base
            d.videoZoomFactor = max(d.minAvailableVideoZoomFactor, min(target, min(d.maxAvailableVideoZoomFactor, 10 * base)))
        }
        publishState()
    }

    private func focusAt(x: Double, y: Double) {
        withDevice { d in
            // Upright display coordinates -> sensor (landscape-right) coordinates.
            let isFront = d.position == .front
            let u = isFront ? 1 - x : x
            let point = CGPoint(x: y, y: 1 - u)
            if d.isFocusPointOfInterestSupported, d.isFocusModeSupported(.autoFocus) {
                d.focusPointOfInterest = point
                d.focusMode = .autoFocus
            }
            if d.isExposurePointOfInterestSupported, d.isExposureModeSupported(.autoExpose) {
                d.exposurePointOfInterest = point
                d.exposureMode = .autoExpose
            }
        }
    }

    private func lock(_ locked: Bool) {
        withDevice { d in
            if locked {
                if d.isFocusModeSupported(.locked) { d.focusMode = .locked }
                if d.isExposureModeSupported(.locked) { d.exposureMode = .locked }
            } else {
                if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
                if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
            }
        }
    }

    private func setExposure(_ ev: Double) {
        withDevice { d in
            let v = max(d.minExposureTargetBias, min(Float(ev), d.maxExposureTargetBias))
            d.setExposureTargetBias(v, completionHandler: nil)
        }
    }

    // MARK: Capture

    private func currentVideoRotation() -> CGFloat {
        switch UIDevice.current.orientation {
        case .landscapeLeft: return 0
        case .landscapeRight: return 180
        case .portraitUpsideDown: return 270
        default: return 90
        }
    }

    private func capture(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard captureResult == nil else {
            result(FlutterError(code: "busy", message: "Capture already running", details: nil))
            return
        }
        guard let d = device else {
            result(FlutterError(code: "not_ready", message: "Camera not started", details: nil))
            return
        }
        let wantHeic = (args["format"] as? String) == "heic" && photoOutput.availablePhotoCodecTypes.contains(.hevc)
        let quality = Double(max(1, min(100, args["jpegQuality"] as? Int ?? 95))) / 100
        let settings: AVCapturePhotoSettings
        if wantHeic {
            settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoQualityKey: max(quality, 0.95)])
        } else {
            settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg, AVVideoQualityKey: max(quality, 0.95)])
        }
        if maxQuality {
            settings.photoQualityPrioritization = .quality
            if let best = d.activeFormat.supportedMaxPhotoDimensions.max(by: {
                Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height)
            }) {
                settings.maxPhotoDimensions = best
            }
        } else {
            settings.photoQualityPrioritization = .balanced
        }
        let supportedFlash = photoOutput.supportedFlashModes
        switch flashMode {
        case "on": if supportedFlash.contains(.on) { settings.flashMode = .on }
        case "auto": if supportedFlash.contains(.auto) { settings.flashMode = .auto }
        default: settings.flashMode = .off
        }
        if let conn = photoOutput.connection(with: .video) {
            if conn.isVideoRotationAngleSupported(currentVideoRotation()) {
                conn.videoRotationAngle = currentVideoRotation()
            }
            // Front camera photos match the (mirrored) preview.
            if conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = (d.position == .front)
            }
        }
        let dir = (args["outputDir"] as? String).map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("captures")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        captureURL = dir.appendingPathComponent("IMG_\(Int(Date().timeIntervalSince1970 * 1000)).\(wantHeic ? "heic" : "jpg")")
        captureResult = result
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    public func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let reply = captureResult
        captureResult = nil
        if let error = error {
            reply?(FlutterError(code: "capture_failed", message: error.localizedDescription, details: nil))
            return
        }
        guard let data = photo.fileDataRepresentation(), let url = captureURL else {
            reply?(FlutterError(code: "capture_failed", message: "No image data", details: nil))
            return
        }
        do {
            try data.write(to: url, options: .atomic)
            try cropPhoto(at: url)
            reply?(describe(url))
        } catch {
            reply?(FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
        }
    }

    /// Upright dimensions and size of an image file.
    private func describe(_ url: URL) -> [String: Any] {
        var w = 0, h = 0
        if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
        {
            w = props[kCGImagePropertyPixelWidth] as? Int ?? 0
            h = props[kCGImagePropertyPixelHeight] as? Int ?? 0
            let o = props[kCGImagePropertyOrientation] as? Int ?? 1
            if o >= 5 && o <= 8 { swap(&w, &h) }
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        return ["path": url.path, "width": w, "height": h,
                "format": url.pathExtension.lowercased() == "heic" ? "heic" : "jpeg", "size": size]
    }

    // MARK: Watermark

    private func applyWatermark(_ args: [String: Any], _ result: @escaping FlutterResult) {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let out = try self.renderWatermark(args)
                DispatchQueue.main.async { result(out) }
            } catch {
                DispatchQueue.main.async {
                    result(FlutterError(code: "watermark_failed", message: error.localizedDescription, details: nil))
                }
            }
        }
    }

    /// Corner / centre logo, or a diagonal repeating pattern ("tiled"). Draws into the current UIKit context.
    private func drawStandaloneLogo(_ logo: UIImage, in size: CGSize, placement: String, widthFraction: CGFloat, opacity: CGFloat, margin: CGFloat) {
        let lw = size.width * widthFraction
        let lh = lw * logo.size.height / max(logo.size.width, 1)
        if placement == "tiled" {
            guard let ctx = UIGraphicsGetCurrentContext() else { return }
            ctx.saveGState()
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: -.pi / 6)
            let reach = hypot(size.width, size.height)
            let stepX = lw * 2.4, stepY = lh * 2.8
            var row = 0
            var y = -reach / 2
            while y < reach / 2 {
                var x = -reach / 2 + (row % 2 == 0 ? 0 : stepX / 2)
                while x < reach / 2 {
                    logo.draw(in: CGRect(x: x, y: y, width: lw, height: lh), blendMode: .normal, alpha: opacity)
                    x += stepX
                }
                y += stepY
                row += 1
            }
            ctx.restoreGState()
            return
        }
        let x: CGFloat
        switch placement {
        case "topRight", "bottomRight": x = size.width - margin - lw
        case "center": x = (size.width - lw) / 2
        default: x = margin
        }
        let y: CGFloat
        switch placement {
        case "topLeft", "topRight": y = margin
        case "center": y = (size.height - lh) / 2
        default: y = size.height - margin - lh
        }
        logo.draw(in: CGRect(x: x, y: y, width: lw, height: lh), blendMode: .normal, alpha: opacity)
    }

    private func watermarkFont(_ key: String, size: CGFloat, bold: Bool) -> UIFont {
        let names: [String: (String, String)] = [
            "serif": ("Georgia", "Georgia-Bold"),
            "mono": ("Menlo-Regular", "Menlo-Bold"),
            "condensed": ("AvenirNextCondensed-Medium", "AvenirNextCondensed-Bold"),
            "handwriting": ("MarkerFelt-Thin", "MarkerFelt-Wide"),
        ]
        if key == "rounded" {
            let base = UIFont.systemFont(ofSize: size, weight: bold ? .bold : .medium)
            if let d = base.fontDescriptor.withDesign(.rounded) { return UIFont(descriptor: d, size: size) }
            return base
        }
        if let pair = names[key], let f = UIFont(name: bold ? pair.1 : pair.0, size: size) { return f }
        return bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
    }

    private func color(_ argb: Int, opacity: Double) -> UIColor {
        let a = Double((argb >> 24) & 0xFF) / 255
        let r = Double((argb >> 16) & 0xFF) / 255
        let g = Double((argb >> 8) & 0xFF) / 255
        let b = Double(argb & 0xFF) / 255
        return UIColor(red: r, green: g, blue: b, alpha: a * opacity)
    }

    private func renderWatermark(_ args: [String: Any]) throws -> [String: Any] {
        let inputPath = args["inputPath"] as! String
        let outputPath = args["outputPath"] as! String
        let lines = (args["lines"] as? [String] ?? []).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let fontScale = CGFloat(args["fontScale"] as? Double ?? 0.028)
        let opacity = args["opacity"] as? Double ?? 1
        let textColor = color(args["textColor"] as? Int ?? 0xFFFF_FFFF, opacity: opacity)
        let position = args["position"] as? String ?? "bottomLeft"
        let align = args["align"] as? String ?? "left"
        let bold = args["bold"] as? Bool ?? false
        let fontKey = args["font"] as? String ?? "sans"
        let marginScale = CGFloat(max(0, min(4, args["marginScale"] as? Double ?? 1)))
        let logoPlacement = args["logoPlacement"] as? String ?? "withText"
        let logoSize = CGFloat(max(0.03, min(0.8, args["logoSize"] as? Double ?? 0.12)))
        let logoOpacity = CGFloat(max(0.02, min(1, args["logoOpacity"] as? Double ?? 1)))
        let quality = CGFloat(max(1, min(100, args["jpegQuality"] as? Int ?? 95))) / 100

        guard let image = UIImage(contentsOfFile: inputPath), let srcRef = CGImageSourceCreateWithURL(URL(fileURLWithPath: inputPath) as CFURL, nil) else {
            throw NSError(domain: "native_camera", code: 1, userInfo: [NSLocalizedDescriptionKey: "decode_failed"])
        }
        let srcProps = (CGImageSourceCopyPropertiesAtIndex(srcRef, 0, nil) as? [CFString: Any]) ?? [:]
        let size = image.size  // upright size (UIImage applies orientation)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            image.draw(in: CGRect(origin: .zero, size: size))
            let logo = (args["logoPath"] as? String).flatMap { UIImage(contentsOfFile: $0) }
            if let mapPath = args["minimapPath"] as? String, let mapImg = UIImage(contentsOfFile: mapPath) {
                let placement = args["minimapPlacement"] as? String ?? "topRight"
                let frac = CGFloat(max(0.05, min(0.6, args["minimapSize"] as? Double ?? 0.22)))
                self.drawStandaloneLogo(mapImg, in: size, placement: placement, widthFraction: frac, opacity: 1, margin: size.width * 0.025 * marginScale)
            }
            guard !lines.isEmpty || logo != nil else { return }
            let fontSize = size.width * fontScale
            let font = self.watermarkFont(fontKey, size: fontSize, bold: bold)
            let shadow = NSShadow()
            shadow.shadowColor = UIColor.black.withAlphaComponent(0.9)
            shadow.shadowBlurRadius = fontSize * 0.15
            shadow.shadowOffset = CGSize(width: 0, height: fontSize * 0.04)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .shadow: shadow]
            let pad = fontSize * 0.6
            let margin = size.width * 0.025 * marginScale
            let lineH = font.lineHeight * 1.15
            let widths = lines.map { ($0 as NSString).size(withAttributes: attrs).width }
            let blockLogo = logoPlacement == "withText" ? logo : nil
            let logoH = blockLogo == nil ? 0 : font.lineHeight * 2.2
            let logoW = blockLogo.map { logoH * $0.size.width / max($0.size.height, 1) } ?? 0
            let gap: CGFloat = (blockLogo != nil && !lines.isEmpty) ? pad * 0.5 : 0
            let blockW = max(widths.max() ?? 0, logoW) + pad * 2
            let textH = lines.isEmpty ? 0 : lineH * CGFloat(lines.count) - (lineH - font.lineHeight)
            let blockH = logoH + gap + textH + pad * 2
            let left: CGFloat
            switch position {
            case "topRight", "bottomRight": left = size.width - margin - blockW
            case "bottomCenter": left = (size.width - blockW) / 2
            default: left = margin
            }
            let top: CGFloat = (position == "topLeft" || position == "topRight") ? margin : size.height - margin - blockH
            var y = top + pad
            if let logo = blockLogo {
                let lx: CGFloat
                switch align {
                case "center": lx = left + (blockW - logoW) / 2
                case "right": lx = left + blockW - pad - logoW
                default: lx = left + pad
                }
                logo.draw(in: CGRect(x: lx, y: y, width: logoW, height: logoH), blendMode: .normal, alpha: CGFloat(opacity))
                y += logoH + gap
            }
            for (i, line) in lines.enumerated() {
                let x: CGFloat
                switch align {
                case "center": x = left + (blockW - widths[i]) / 2
                case "right": x = left + blockW - pad - widths[i]
                default: x = left + pad
                }
                (line as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
                y += lineH
            }
            if let logo = logo, logoPlacement != "withText" {
                drawStandaloneLogo(logo, in: size, placement: logoPlacement, widthFraction: logoSize, opacity: logoOpacity, margin: margin)
            }
        }
        guard let cg = rendered.cgImage,
              let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outputPath) as CFURL, "public.jpeg" as CFString, 1, nil)
        else { throw NSError(domain: "native_camera", code: 2, userInfo: [NSLocalizedDescriptionKey: "encode_failed"]) }

        // Keep the original EXIF; pixels are already upright so orientation = 1.
        var props = srcProps
        props[kCGImagePropertyOrientation] = 1
        var exif = (props[kCGImagePropertyExifDictionary] as? [CFString: Any]) ?? [:]
        var tiff = (props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]) ?? [:]
        tiff[kCGImagePropertyTIFFOrientation] = 1
        let ts = Date(timeIntervalSince1970: (args["timestampMillis"] as? Double ?? Date().timeIntervalSince1970 * 1000) / 1000)
        let f = DateFormatter()
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        exif[kCGImagePropertyExifDateTimeOriginal] = f.string(from: ts)
        exif[kCGImagePropertyExifDateTimeDigitized] = f.string(from: ts)
        exif[kCGImagePropertyExifPixelXDimension] = Int(size.width)
        exif[kCGImagePropertyExifPixelYDimension] = Int(size.height)
        tiff[kCGImagePropertyTIFFDateTime] = f.string(from: ts)
        if let lat = args["latitude"] as? Double, let lon = args["longitude"] as? Double {
            var gps: [CFString: Any] = [
                kCGImagePropertyGPSLatitude: abs(lat),
                kCGImagePropertyGPSLatitudeRef: lat >= 0 ? "N" : "S",
                kCGImagePropertyGPSLongitude: abs(lon),
                kCGImagePropertyGPSLongitudeRef: lon >= 0 ? "E" : "W",
            ]
            if let alt = args["altitude"] as? Double {
                gps[kCGImagePropertyGPSAltitude] = abs(alt)
                gps[kCGImagePropertyGPSAltitudeRef] = alt >= 0 ? 0 : 1
            }
            props[kCGImagePropertyGPSDictionary] = gps
        }
        props[kCGImagePropertyExifDictionary] = exif
        props[kCGImagePropertyTIFFDictionary] = tiff
        props[kCGImageDestinationLossyCompressionQuality] = quality
        CGImageDestinationAddImage(dest, cg, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
            throw NSError(domain: "native_camera", code: 3, userInfo: [NSLocalizedDescriptionKey: "write_failed"])
        }
        return describe(URL(fileURLWithPath: outputPath))
    }
}

// MARK: - Video

extension NativeCameraPlugin {
    /// Switches the session between still (.photo preset) and video (1080p + movie output).
    fileprivate func setMode(_ mode: String, _ result: @escaping FlutterResult) {
        let wantVideo = mode == "video"
        if movieOutput.isRecording {
            result(FlutterError(code: "recording_in_progress", message: "Stop recording first", details: nil))
            return
        }
        if wantVideo == videoMode {
            result(nil)
            return
        }
        let apply: (Bool) -> Void = { audioGranted in
            self.sessionQueue.async {
                self.session.beginConfiguration()
                if wantVideo {
                    let preset: AVCaptureSession.Preset = self.session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
                    self.session.sessionPreset = preset
                    if self.session.canAddOutput(self.movieOutput) { self.session.addOutput(self.movieOutput) }
                    if audioGranted, self.audioInput == nil,
                       let mic = AVCaptureDevice.default(for: .audio),
                       let micInput = try? AVCaptureDeviceInput(device: mic),
                       self.session.canAddInput(micInput)
                    {
                        self.session.addInput(micInput)
                        self.audioInput = micInput
                    }
                } else {
                    self.session.removeOutput(self.movieOutput)
                    if let a = self.audioInput {
                        self.session.removeInput(a)
                        self.audioInput = nil
                    }
                    self.session.sessionPreset = .photo
                }
                self.videoMode = wantVideo
                self.configureConnections()
                if let d = self.device { self.configurePhotoOutput(d) }
                self.session.commitConfiguration()
                DispatchQueue.main.async {
                    self.publishState()
                    result(nil)
                }
            }
        }
        if wantVideo {
            AVCaptureDevice.requestAccess(for: .audio) { apply($0) }
        } else {
            apply(false)
        }
    }

    fileprivate func startRecording(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard videoMode, session.outputs.contains(movieOutput) else {
            result(FlutterError(code: "not_in_video_mode", message: "Switch to video mode first", details: nil))
            return
        }
        guard !movieOutput.isRecording else {
            result(FlutterError(code: "already_recording", message: "Already recording", details: nil))
            return
        }
        let dir = (args["outputDir"] as? String).map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("captures")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("VID_\(Int(Date().timeIntervalSince1970 * 1000)).mp4")
        try? FileManager.default.removeItem(at: url)
        if let conn = movieOutput.connection(with: .video) {
            let angle = currentVideoRotation()
            if conn.isVideoRotationAngleSupported(angle) { conn.videoRotationAngle = angle }
            // Front camera video matches the mirrored preview.
            if conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = (device?.position == .front)
            }
            // H.264 plays everywhere (Zalo, Messenger, e-mail).
            if movieOutput.availableVideoCodecTypes.contains(.h264) {
                movieOutput.setOutputSettings([AVVideoCodecKey: AVVideoCodecType.h264], for: conn)
            }
        }
        movieOutput.startRecording(to: url, recordingDelegate: self)
        result(nil)
    }

    fileprivate func stopRecording(_ result: @escaping FlutterResult) {
        guard movieOutput.isRecording else {
            result(FlutterError(code: "not_recording", message: "Not recording", details: nil))
            return
        }
        recordResult = result
        movieOutput.stopRecording()
    }

    public func fileOutput(
        _ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection], error: Error?
    ) {
        let reply = recordResult
        recordResult = nil
        // Some "errors" (e.g. disk limit reached) still leave a usable file.
        let succeeded = (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? (error == nil)
        guard succeeded, FileManager.default.fileExists(atPath: outputFileURL.path) else {
            reply?(FlutterError(code: "record_failed", message: error?.localizedDescription ?? "Recording failed", details: nil))
            return
        }
        let info = describeVideo(outputFileURL)
        if (info["durationMs"] as? Int ?? 0) < 300 {
            try? FileManager.default.removeItem(at: outputFileURL)
            reply?(FlutterError(code: "record_too_short", message: "record_too_short", details: nil))
            return
        }
        cropVideo(at: outputFileURL) { [weak self] finalURL in
            DispatchQueue.main.async {
                reply?(finalURL == outputFileURL ? info : (self?.describeVideo(finalURL) ?? info))
            }
        }
    }

    /// Upright size, duration and byte size of a video file.
    fileprivate func describeVideo(_ url: URL) -> [String: Any] {
        let asset = AVURLAsset(url: url)
        let seconds = CMTimeGetSeconds(asset.duration)
        var w = 0, h = 0, bitrate = 0
        if let track = asset.tracks(withMediaType: .video).first {
            let r = CGRect(origin: .zero, size: track.naturalSize).applying(track.preferredTransform)
            w = Int(abs(r.width).rounded())
            h = Int(abs(r.height).rounded())
            bitrate = Int(track.estimatedDataRate)
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        return [
            "path": url.path, "width": w, "height": h, "format": "mp4", "size": size,
            "durationMs": Int((seconds.isFinite ? seconds : 0) * 1000), "bitrate": bitrate,
        ]
    }

    fileprivate func videoThumbnail(_ args: [String: Any], _ result: @escaping FlutterResult) {
        guard let inputPath = args["inputPath"] as? String, let outputPath = args["outputPath"] as? String else {
            result(FlutterError(code: "thumbnail_failed", message: "bad_arguments", details: nil))
            return
        }
        let maxSide = CGFloat(max(64, args["maxSide"] as? Int ?? 640))
        DispatchQueue.global(qos: .utility).async {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: inputPath)))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxSide, height: maxSide)
            do {
                let cg = try generator.copyCGImage(at: CMTime(seconds: 0.3, preferredTimescale: 600), actualTime: nil)
                guard let data = UIImage(cgImage: cg).jpegData(compressionQuality: 0.85) else {
                    throw NSError(domain: "native_camera", code: 4, userInfo: [NSLocalizedDescriptionKey: "encode_failed"])
                }
                try data.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
                let out: [String: Any] = ["path": outputPath, "width": cg.width, "height": cg.height, "format": "jpeg", "size": data.count]
                DispatchQueue.main.async { result(out) }
            } catch {
                DispatchQueue.main.async {
                    result(FlutterError(code: "thumbnail_failed", message: error.localizedDescription, details: nil))
                }
            }
        }
    }

    // MARK: Burn the watermark into a video

    fileprivate func applyVideoWatermark(_ args: [String: Any], _ result: @escaping FlutterResult) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.renderVideoWatermark(args) { value in
                DispatchQueue.main.async { result(value) }
            }
        }
    }

    /// Re-exports the clip with a Core Animation text layer whose string changes once per second
    /// (so the clock keeps running). Same layout maths as the still-photo watermark.
    private func renderVideoWatermark(_ args: [String: Any], completion: @escaping (Any) -> Void) {
        func fail(_ message: String) {
            completion(FlutterError(code: "watermark_failed", message: message, details: nil))
        }
        guard let inputPath = args["inputPath"] as? String,
              let outputPath = args["outputPath"] as? String,
              let frames = args["frames"] as? [[String]], !frames.isEmpty
        else {
            fail("bad_arguments")
            return
        }
        let asset = AVURLAsset(url: URL(fileURLWithPath: inputPath))
        guard let sourceVideo = asset.tracks(withMediaType: .video).first else {
            fail("no_video_track")
            return
        }
        let duration = asset.duration
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            fail("composition_failed")
            return
        }
        do {
            let range = CMTimeRange(start: .zero, duration: duration)
            try videoTrack.insertTimeRange(range, of: sourceVideo, at: .zero)
            if let sourceAudio = asset.tracks(withMediaType: .audio).first,
               let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            {
                try audioTrack.insertTimeRange(range, of: sourceAudio, at: .zero)
            }
        } catch {
            fail(error.localizedDescription)
            return
        }

        // Recorded video is stored sideways with a rotation transform: render it upright.
        let transform = sourceVideo.preferredTransform
        let uprightRect = CGRect(origin: .zero, size: sourceVideo.naturalSize).applying(transform)
        let renderSize = CGSize(width: abs(uprightRect.width), height: abs(uprightRect.height))

        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
        layerInstruction.setTransform(transform, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        instruction.layerInstructions = [layerInstruction]
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        let fps = sourceVideo.nominalFrameRate > 0 ? sourceVideo.nominalFrameRate : 30
        videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(fps.rounded()))
        videoComposition.instructions = [instruction]

        // ---- Text style (mirrors the still-photo renderer) ----
        let fontScale = CGFloat(args["fontScale"] as? Double ?? 0.028)
        let opacity = args["opacity"] as? Double ?? 1
        let textColor = color(args["textColor"] as? Int ?? 0xFFFF_FFFF, opacity: opacity)
        let position = args["position"] as? String ?? "bottomLeft"
        let align = args["align"] as? String ?? "left"
        let bold = args["bold"] as? Bool ?? false
        let fontKey = args["font"] as? String ?? "sans"
        let marginScale = CGFloat(max(0, min(4, args["marginScale"] as? Double ?? 1)))
        let logoPlacement = args["logoPlacement"] as? String ?? "withText"
        let logoSize = CGFloat(max(0.03, min(0.8, args["logoSize"] as? Double ?? 0.12)))
        let logoOpacity = Float(max(0.02, min(1, args["logoOpacity"] as? Double ?? 1)))
        let fontSize = renderSize.width * fontScale
        let font = watermarkFont(fontKey, size: fontSize, bold: bold)
        let shadow = NSShadow()
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.9)
        shadow.shadowBlurRadius = fontSize * 0.15
        shadow.shadowOffset = CGSize(width: 0, height: fontSize * 0.05)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = font.lineHeight * 0.15
        let alignment: NSTextAlignment = align == "center" ? .center : (align == "right" ? .right : .left)
        paragraph.alignment = alignment
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: textColor, .shadow: shadow, .paragraphStyle: paragraph,
        ]
        let strings = frames.map { lines in
            NSAttributedString(
                string: lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: "\n"),
                attributes: attrs)
        }
        let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        var textW: CGFloat = 0, textH: CGFloat = 0
        for s in strings {
            let b = s.boundingRect(with: unbounded, options: [.usesLineFragmentOrigin], context: nil)
            textW = max(textW, ceil(b.width))
            textH = max(textH, ceil(b.height))
        }
        let hasText = textW > 0
        if !hasText { textH = 0 }
        let logo = (args["logoPath"] as? String).flatMap { UIImage(contentsOfFile: $0) }
        guard hasText || logo != nil else {
            fail("nothing_to_draw")
            return
        }

        let pad = fontSize * 0.6
        let margin = renderSize.width * 0.025 * marginScale
        let blockLogo = logoPlacement == "withText" ? logo : nil
        let logoH = blockLogo == nil ? 0 : font.lineHeight * 2.2
        let logoW = blockLogo.map { logoH * $0.size.width / max($0.size.height, 1) } ?? 0
        let gap: CGFloat = (blockLogo != nil && hasText) ? pad * 0.5 : 0
        let blockW = max(textW, logoW) + pad * 2
        let blockH = logoH + gap + textH + pad * 2
        let left: CGFloat
        switch position {
        case "topRight", "bottomRight": left = renderSize.width - margin - blockW
        case "bottomCenter": left = (renderSize.width - blockW) / 2
        default: left = margin
        }
        let top: CGFloat = (position == "topLeft" || position == "topRight") ? margin : renderSize.height - margin - blockH
        // Core Animation layers in the export tool use a bottom-left origin.
        func caY(top t: CGFloat, height h: CGFloat) -> CGFloat { renderSize.height - t - h }

        let parent = CALayer()
        parent.frame = CGRect(origin: .zero, size: renderSize)
        let videoLayer = CALayer()
        videoLayer.frame = parent.frame
        parent.addSublayer(videoLayer)

        var y = top + pad
        if let logo = blockLogo, let cg = logo.cgImage {
            let lx: CGFloat
            switch align {
            case "center": lx = left + (blockW - logoW) / 2
            case "right": lx = left + blockW - pad - logoW
            default: lx = left + pad
            }
            let logoLayer = CALayer()
            logoLayer.contents = cg
            logoLayer.contentsGravity = .resizeAspect
            logoLayer.opacity = Float(opacity)
            logoLayer.frame = CGRect(x: lx, y: caY(top: y, height: logoH), width: logoW, height: logoH)
            parent.addSublayer(logoLayer)
            y += logoH + gap
        }
        if let logo = logo, let cg = logo.cgImage, logoPlacement != "withText" {
            let lw = renderSize.width * logoSize
            let lh = lw * logo.size.height / max(logo.size.width, 1)
            func addLogo(_ frame: CGRect, to layer: CALayer) {
                let l = CALayer()
                l.contents = cg
                l.contentsGravity = .resizeAspect
                l.opacity = logoOpacity
                l.frame = frame
                layer.addSublayer(l)
            }
            if logoPlacement == "tiled" {
                // Rotated container holding a grid of logos (bottom-left origin).
                let reach = hypot(renderSize.width, renderSize.height)
                let tiles = CALayer()
                tiles.frame = CGRect(x: (renderSize.width - reach) / 2, y: (renderSize.height - reach) / 2, width: reach, height: reach)
                tiles.transform = CATransform3DMakeRotation(.pi / 6, 0, 0, 1)
                let stepX = lw * 2.4, stepY = lh * 2.8
                var row = 0
                var ty: CGFloat = 0
                while ty < reach {
                    var tx: CGFloat = row % 2 == 0 ? 0 : stepX / 2
                    while tx < reach {
                        addLogo(CGRect(x: tx, y: ty, width: lw, height: lh), to: tiles)
                        tx += stepX
                    }
                    ty += stepY
                    row += 1
                }
                parent.addSublayer(tiles)
            } else {
                let sx: CGFloat
                switch logoPlacement {
                case "topRight", "bottomRight": sx = renderSize.width - margin - lw
                case "center": sx = (renderSize.width - lw) / 2
                default: sx = margin
                }
                let sTop: CGFloat
                switch logoPlacement {
                case "topLeft", "topRight": sTop = margin
                case "center": sTop = (renderSize.height - lh) / 2
                default: sTop = renderSize.height - margin - lh
                }
                addLogo(CGRect(x: sx, y: caY(top: sTop, height: lh), width: lw, height: lh), to: parent)
            }
        }
        if hasText {
            let textLayer = CATextLayer()
            textLayer.contentsScale = 1
            textLayer.isWrapped = true
            textLayer.truncationMode = .none
            textLayer.alignmentMode = align == "center" ? .center : (align == "right" ? .right : .left)
            textLayer.frame = CGRect(x: left + pad, y: caY(top: y, height: textH), width: blockW - pad * 2, height: textH)
            textLayer.string = strings[0]
            // One value per second; discrete so the text jumps instead of cross-fading.
            let animation = CAKeyframeAnimation(keyPath: "string")
            animation.values = strings
            animation.keyTimes = strings.indices.map { NSNumber(value: Double($0) / Double(strings.count)) }
            animation.calculationMode = .discrete
            animation.duration = Double(strings.count)
            animation.beginTime = AVCoreAnimationBeginTimeAtZero
            animation.isRemovedOnCompletion = false
            textLayer.add(animation, forKey: "clock")
            parent.addSublayer(textLayer)
        }
        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parent)

        let outURL = URL(fileURLWithPath: outputPath)
        try? FileManager.default.removeItem(at: outURL)
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            fail("export_session_failed")
            return
        }
        export.outputURL = outURL
        export.outputFileType = .mp4
        export.videoComposition = videoComposition
        export.shouldOptimizeForNetworkUse = true
        export.exportAsynchronously {
            if export.status == .completed {
                completion(self.describeVideo(outURL))
            } else {
                try? FileManager.default.removeItem(at: outURL)
                fail(export.error?.localizedDescription ?? "export_failed")
            }
        }
    }
}
