import AVFoundation
import Flutter
import ImageIO
import UIKit

/// AVFoundation implementation of the native_camera API.
///
/// NOTE: written on Windows, not yet compiled. See docs/TESTING.md for the
/// macOS checklist.
public class NativeCameraPlugin: NSObject, FlutterPlugin, FlutterTexture, FlutterStreamHandler,
    AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate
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
                self.session.inputs.forEach { self.session.removeInput($0) }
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
        sessionQueue.async {
            self.session.stopRunning()
            self.session.inputs.forEach { self.session.removeInput($0) }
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
        if let conn = photoOutput.connection(with: .video), conn.isVideoRotationAngleSupported(currentVideoRotation()) {
            conn.videoRotationAngle = currentVideoRotation()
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
        let bgColor = color(args["backgroundColor"] as? Int ?? 0x9900_0000, opacity: opacity)
        let position = args["position"] as? String ?? "bottomLeft"
        let align = args["align"] as? String ?? "left"
        let bold = args["bold"] as? Bool ?? false
        let fontKey = args["font"] as? String ?? "sans"
        let marginScale = CGFloat(max(0, min(4, args["marginScale"] as? Double ?? 1)))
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
            guard !lines.isEmpty || logo != nil else { return }
            let fontSize = size.width * fontScale
            let font = self.watermarkFont(fontKey, size: fontSize, bold: bold)
            let shadow = NSShadow()
            shadow.shadowColor = UIColor.black.withAlphaComponent(0.8)
            shadow.shadowBlurRadius = fontSize * 0.08
            shadow.shadowOffset = CGSize(width: 0, height: fontSize * 0.04)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .shadow: shadow]
            let pad = fontSize * 0.6
            let margin = size.width * 0.025 * marginScale
            let lineH = font.lineHeight * 1.15
            let widths = lines.map { ($0 as NSString).size(withAttributes: attrs).width }
            let logoH = logo == nil ? 0 : font.lineHeight * 2.2
            let logoW = logo.map { logoH * $0.size.width / max($0.size.height, 1) } ?? 0
            let gap: CGFloat = (logo != nil && !lines.isEmpty) ? pad * 0.5 : 0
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
            let rect = CGRect(x: left, y: top, width: blockW, height: blockH)
            bgColor.setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: pad * 0.5).fill()
            var y = top + pad
            if let logo = logo {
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
