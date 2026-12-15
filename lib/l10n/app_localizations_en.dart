// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'TimestampCamera';

  @override
  String get noLocation => 'No location';

  @override
  String get cameraPermissionNeeded =>
      'Camera access is needed to take photos. Please allow it in Settings.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get retry => 'Try again';

  @override
  String get flash => 'Flash';

  @override
  String get grid => 'Grid';

  @override
  String get steady => 'Steady';

  @override
  String get holdSteady => 'Hold steady';

  @override
  String get lockFocus => 'Lock focus and exposure';

  @override
  String get settings => 'Settings';

  @override
  String get gallery => 'Gallery';

  @override
  String get shutter => 'Take photo';

  @override
  String get flipCamera => 'Switch camera';

  @override
  String get errPermission =>
      'Permission denied. Please allow access in Settings.';

  @override
  String get errCameraBusy =>
      'The camera is in use by another app. Close it and try again.';

  @override
  String get errOutOfMemory =>
      'Not enough storage or memory. Free some space and try again.';

  @override
  String get errCapture => 'Could not take the photo. Please try again.';

  @override
  String get errWatermark => 'Could not add the watermark to the photo.';

  @override
  String get errSave => 'Could not save the photo.';

  @override
  String get errRecordTooShort => 'The video was too short to save.';

  @override
  String get modePhoto => 'Photo';

  @override
  String get modeVideo => 'Video';

  @override
  String get processingVideo => 'Adding watermark to video…';

  @override
  String get recordingLabel => 'REC';

  @override
  String get videoLabel => 'Video';

  @override
  String get errNotFound => 'Photo not found.';

  @override
  String get errUnknown => 'Something went wrong. Please try again.';

  @override
  String get savedToGallery => 'Saved to the TimestampCamera album';

  @override
  String get deletePhotoTitle => 'Delete this photo?';

  @override
  String deletePhotosTitle(int count) {
    return 'Delete $count photos?';
  }

  @override
  String get deletePhotoBody =>
      'This removes it from the app. Copies saved in your phone gallery are not affected.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get photo => 'Photo';

  @override
  String get blurWarning => 'This photo may be blurry. Retake?';

  @override
  String get retake => 'Retake';

  @override
  String get lowLightWarning =>
      'Low light. Turn on the flash or hold the phone steadier.';

  @override
  String get mockLocation => 'Location may be simulated';

  @override
  String get saved => 'Saved';

  @override
  String get save => 'Save';

  @override
  String get share => 'Share';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get filterByDate => 'Filter by date';

  @override
  String get noPhotos => 'No photos yet';

  @override
  String get sectionPhoto => 'Photo';

  @override
  String get photoQuality => 'Quality';

  @override
  String get qualityMax => 'Maximum';

  @override
  String get qualityBalanced => 'Balanced';

  @override
  String get photoFormat => 'Format';

  @override
  String get formatHint => 'HEIC is used on iOS only; Android saves JPEG.';

  @override
  String get extensions => 'HDR / Night mode';

  @override
  String get extensionsHint =>
      'Use the phone\'s HDR or night processing when available.';

  @override
  String get sectionAntiBlur => 'Anti-blur';

  @override
  String get burst => 'Burst of 3 (pick the sharpest)';

  @override
  String get burstHint => 'Takes 3 shots and keeps the sharpest one.';

  @override
  String get burstOff => 'Off';

  @override
  String get burstAuto => 'Low light';

  @override
  String get burstOn => 'Always';

  @override
  String get captureWhenSteady => 'Capture when steady';

  @override
  String get captureWhenSteadyHint =>
      'Waits up to 1 second until the phone stops shaking.';

  @override
  String get sectionWatermark => 'Watermark';

  @override
  String get watermarkEnabled => 'Add watermark';

  @override
  String get editWatermark => 'Edit watermark';

  @override
  String get saveOriginal => 'Also keep original';

  @override
  String get saveOriginalHint =>
      'Keeps a copy without the watermark inside the app.';

  @override
  String get sectionApp => 'App';

  @override
  String get language => 'Language';

  @override
  String get systemDefault => 'System default';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get about => 'About & privacy';

  @override
  String get aboutTagline =>
      'High-quality photos with time, place and notes stamped on.';

  @override
  String get privacyTitle => 'Privacy';

  @override
  String get privacyBody =>
      'All photos, locations and settings stay on your phone. The app has no ads, no analytics and no account. The only network request is an optional address lookup from coordinates.';

  @override
  String get permCameraWhy => 'Camera: to take photos.';

  @override
  String get permLocationWhy =>
      'Location: to stamp coordinates and address on photos. Optional.';

  @override
  String get permPhotosWhy => 'Photo library: to save photos to your gallery.';

  @override
  String get onb1Title => 'Best possible photo quality';

  @override
  String get onb1Body =>
      'Photos are taken at the full resolution of your camera sensor.';

  @override
  String get onb2Title => 'Time, place and notes';

  @override
  String get onb2Body =>
      'Stamp date, time, GPS, address and your own notes directly on the photo.';

  @override
  String get onb3Title => 'Works offline';

  @override
  String get onb3Body =>
      'Everything is stored on your phone. No account, no tracking.';

  @override
  String get onb4Title => 'Permissions';

  @override
  String get next => 'Next';

  @override
  String get grantAndStart => 'Allow and start';

  @override
  String get fieldDateTime => 'Date and time';

  @override
  String get fieldTimezone => 'Time zone';

  @override
  String get fieldCoordinates => 'Coordinates';

  @override
  String get fieldAddress => 'Address';

  @override
  String get fieldAltitude => 'Altitude';

  @override
  String get fieldCompass => 'Compass';

  @override
  String get fieldNote => 'Note';

  @override
  String get fieldProject => 'Project name';

  @override
  String get fieldAuthor => 'Photographer name';

  @override
  String get tplMinimal => 'Minimal';

  @override
  String get tplFull => 'Full';

  @override
  String get tplDelivery => 'Delivery';

  @override
  String get tplConstruction => 'Construction site';

  @override
  String get tplAttendance => 'Attendance';

  @override
  String get templates => 'Templates';

  @override
  String get fieldsOrder => 'Fields and order';

  @override
  String get texts => 'Text';

  @override
  String get dateFormat => 'Date format';

  @override
  String get timezone => 'Time zone';

  @override
  String get size => 'Size';

  @override
  String get opacity => 'Opacity';

  @override
  String get bold => 'Bold';

  @override
  String get position => 'Position';

  @override
  String get alignment => 'Alignment';

  @override
  String get textColor => 'Text color';

  @override
  String get backgroundColor => 'Background';

  @override
  String get posTopLeft => 'Top left';

  @override
  String get posTopRight => 'Top right';

  @override
  String get posBottomLeft => 'Bottom left';

  @override
  String get posBottomRight => 'Bottom right';

  @override
  String get posBottomCenter => 'Bottom center';

  @override
  String get logo => 'Logo';

  @override
  String get sectionFileNaming => 'File names';

  @override
  String get filePrefix => 'File name prefix';

  @override
  String get nameModeDateTime => 'Date + time';

  @override
  String get nameModeCounter => 'Counter';

  @override
  String exampleName(String name) {
    return 'Example: $name';
  }

  @override
  String get resetCounter => 'Reset photo counter';

  @override
  String get rename => 'Rename';

  @override
  String get renameTitle => 'Rename photo';

  @override
  String get fileNameLabel => 'File name';

  @override
  String get renamed => 'Renamed';

  @override
  String get renameFailed => 'Could not rename';

  @override
  String get aspectRatio => 'Frame ratio';

  @override
  String get timer => 'Timer';

  @override
  String get off => 'Off';

  @override
  String get quickOptions => 'Quick options';

  @override
  String get intervalShooting => 'Interval shooting';

  @override
  String intervalRunning(int count) {
    return 'Recording $count shots';
  }

  @override
  String get touchToShoot => 'Touch screen to shoot';

  @override
  String get shutterSound => 'Shutter sound';

  @override
  String get gpsSearching => 'Finding GPS...';

  @override
  String get gpsOk => 'GPS ready';

  @override
  String get font => 'Font';

  @override
  String get fontSans => 'Sans';

  @override
  String get fontSerif => 'Serif';

  @override
  String get fontMono => 'Monospace';

  @override
  String get fontCondensed => 'Condensed';

  @override
  String get fontRounded => 'Rounded';

  @override
  String get fontHandwriting => 'Handwriting';

  @override
  String get margin => 'Margin';

  @override
  String get fieldSpeed => 'Speed';

  @override
  String get fieldIndex => 'Photo number';

  @override
  String get chooseLogo => 'Choose logo';

  @override
  String get removeLogo => 'Remove logo';

  @override
  String get inventoryReportTitle => 'Device inventory report';

  @override
  String devicesCount(int count) {
    return 'Total devices: $count';
  }

  @override
  String get noPhotoFile => 'Photo no longer available';

  @override
  String get exportInventoryPdf => 'Export PDF';

  @override
  String get minimap => 'Mini-map';

  @override
  String get minimapShow => 'Stamp a small map on the photo';

  @override
  String get minimapHint =>
      'Needs location. Without downloaded map tiles a simple locator grid with a pin and north arrow is stamped.';

  @override
  String get minimapOnline => 'Download OpenStreetMap tiles';

  @override
  String get minimapOnlineHint =>
      'Pre-loads the map while the preview is open (your coordinates are sent to OpenStreetMap). Off: fully offline.';

  @override
  String get deviceLogs => 'Device Excel files';

  @override
  String get noDeviceLogs =>
      'No files yet. Scan device info, then add it to Excel.';

  @override
  String rowsCount(int count) {
    return '$count rows';
  }

  @override
  String deleteLogTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get deleteLogBody =>
      'All logged rows will be removed. Photos are not affected.';

  @override
  String get scanAfterCapture => 'Scan device info after each photo';

  @override
  String get skipScan => 'Skip';

  @override
  String get addAndNext => 'Add and shoot next';

  @override
  String get scanInfo => 'Scan device info';

  @override
  String get scanInfoShort => 'Scan device';

  @override
  String get scanning => 'Reading text from the photo...';

  @override
  String get serialNumber => 'Serial number (S/N)';

  @override
  String get macAddress => 'MAC address';

  @override
  String get deviceModel => 'Model';

  @override
  String get noteLabel => 'Note';

  @override
  String get addToExcel => 'Add to Excel';

  @override
  String get shareExcel => 'Share Excel file';

  @override
  String get rescan => 'Scan again';

  @override
  String get rawText => 'Recognised text';

  @override
  String get scanNothing =>
      'Could not read a serial, MAC or model. You can type them in.';

  @override
  String get aiVerify => 'Check with AI (Gemini)';

  @override
  String get aiKeyTitle => 'Gemini API key';

  @override
  String get aiKeyHint => 'Paste your key from Google AI Studio';

  @override
  String get aiKeyPrivacy =>
      'While a key is saved, each scan first sends only the recognised text to Google; if that is unclear it also sends the label photo (downscaled). Remove the key to turn this off. The key stays on this phone.';

  @override
  String get aiErrKey => 'The API key is missing or was rejected.';

  @override
  String get aiErrQuota => 'Gemini quota reached. Try again later.';

  @override
  String get aiErrNetwork => 'Could not reach Gemini (no connection?).';

  @override
  String get aiErrParse => 'Gemini returned an unreadable answer.';

  @override
  String get aiDone => 'Filled in from AI. Please check against the label.';

  @override
  String get aiOffline =>
      'Offline: saved from on-device reading. AI will double-check automatically when you are online.';

  @override
  String get aiPendingChip => 'Waiting for AI check';

  @override
  String addedToExcel(int count) {
    return 'Added to Excel ($count rows)';
  }

  @override
  String get duplicateSerial =>
      'Note: this serial number is already in the list.';

  @override
  String excelFileHint(String name, int count) {
    return 'File: $name ($count rows)';
  }

  @override
  String get colIndex => 'No.';

  @override
  String get colTime => 'Time';

  @override
  String get colLatitude => 'Latitude';

  @override
  String get colLongitude => 'Longitude';

  @override
  String get colAddress => 'Address';

  @override
  String get colPhoto => 'Photo';

  @override
  String get loggedRows => 'Logged rows';

  @override
  String get profiles => 'Profiles (site, deliveries...)';

  @override
  String get newProfile => 'Save as new profile';

  @override
  String get profileName => 'Profile name';

  @override
  String get profileHint =>
      'Tap to switch, long-press to rename or delete. Watermark edits are saved into the active profile.';

  @override
  String get quickNotes => 'Quick notes';

  @override
  String get addQuickNote => 'Add to quick notes';

  @override
  String get quickNotesHint =>
      'Tap to fill, long-press to remove. Use the keyboard microphone for voice input.';

  @override
  String get logoWithText => 'With text';

  @override
  String get logoTopLeft => 'Top left';

  @override
  String get logoTopRight => 'Top right';

  @override
  String get logoBottomLeft => 'Bottom left';

  @override
  String get logoBottomRight => 'Bottom right';

  @override
  String get logoCenter => 'Centre (faint)';

  @override
  String get logoTiled => 'Tiled (anti-copy)';

  @override
  String get logoSize => 'Logo size';

  @override
  String get logoOpacity => 'Logo opacity';

  @override
  String get sizeLabel => 'Size';

  @override
  String get ntpTitle => 'Network time (NTP)';

  @override
  String get ntpHint =>
      'Correct the stamped time using an internet time server. Needs a connection only to sync, shooting stays offline.';

  @override
  String get sha256Label => 'SHA-256 of original';

  @override
  String get hashCopied => 'Hash copied';

  @override
  String get exportPdf => 'Export PDF report';

  @override
  String get pdfReportTitle => 'Photo report';

  @override
  String get pdfGenerating => 'Creating PDF…';

  @override
  String get pdfFailed => 'Could not create the PDF';

  @override
  String get pdfNoPhotos => 'Select at least one photo (videos are skipped)';

  @override
  String pdfPageOf(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String pdfGeneratedAt(String time) {
    return 'Generated $time';
  }

  @override
  String get tplInspection => 'Inspection / QC';

  @override
  String get tplRealEstate => 'Real estate';

  @override
  String get tplSecurity => 'Patrol / security';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String updateAvailable(String version) {
    return 'New version $version available';
  }

  @override
  String get downloadUpdate => 'Download update';

  @override
  String get releaseNotes => 'What is new';

  @override
  String get upToDate => 'You have the latest version';

  @override
  String get updateCheckFailed => 'Could not check (no connection?)';

  @override
  String get checkForUpdates => 'Check for updates';

  @override
  String get updateCheckNote =>
      'Only contacts GitHub when you tap the button. Nothing is sent about you.';
}
