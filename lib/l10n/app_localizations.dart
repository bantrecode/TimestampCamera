import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'TimestampCamera'**
  String get appName;

  /// No description provided for @noLocation.
  ///
  /// In en, this message translates to:
  /// **'No location'**
  String get noLocation;

  /// No description provided for @cameraPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Camera access is needed to take photos. Please allow it in Settings.'**
  String get cameraPermissionNeeded;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @flash.
  ///
  /// In en, this message translates to:
  /// **'Flash'**
  String get flash;

  /// No description provided for @grid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get grid;

  /// No description provided for @steady.
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get steady;

  /// No description provided for @holdSteady.
  ///
  /// In en, this message translates to:
  /// **'Hold steady'**
  String get holdSteady;

  /// No description provided for @lockFocus.
  ///
  /// In en, this message translates to:
  /// **'Lock focus and exposure'**
  String get lockFocus;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @shutter.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get shutter;

  /// No description provided for @flipCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get flipCamera;

  /// No description provided for @errPermission.
  ///
  /// In en, this message translates to:
  /// **'Permission denied. Please allow access in Settings.'**
  String get errPermission;

  /// No description provided for @errCameraBusy.
  ///
  /// In en, this message translates to:
  /// **'The camera is in use by another app. Close it and try again.'**
  String get errCameraBusy;

  /// No description provided for @errOutOfMemory.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage or memory. Free some space and try again.'**
  String get errOutOfMemory;

  /// No description provided for @errCapture.
  ///
  /// In en, this message translates to:
  /// **'Could not take the photo. Please try again.'**
  String get errCapture;

  /// No description provided for @errWatermark.
  ///
  /// In en, this message translates to:
  /// **'Could not add the watermark to the photo.'**
  String get errWatermark;

  /// No description provided for @errSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save the photo.'**
  String get errSave;

  /// No description provided for @errRecordTooShort.
  ///
  /// In en, this message translates to:
  /// **'The video was too short to save.'**
  String get errRecordTooShort;

  /// No description provided for @modePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get modePhoto;

  /// No description provided for @modeVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get modeVideo;

  /// No description provided for @processingVideo.
  ///
  /// In en, this message translates to:
  /// **'Adding watermark to video…'**
  String get processingVideo;

  /// No description provided for @recordingLabel.
  ///
  /// In en, this message translates to:
  /// **'REC'**
  String get recordingLabel;

  /// No description provided for @videoLabel.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoLabel;

  /// No description provided for @errNotFound.
  ///
  /// In en, this message translates to:
  /// **'Photo not found.'**
  String get errNotFound;

  /// No description provided for @errUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errUnknown;

  /// No description provided for @savedToGallery.
  ///
  /// In en, this message translates to:
  /// **'Saved to the TimestampCamera album'**
  String get savedToGallery;

  /// No description provided for @deletePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this photo?'**
  String get deletePhotoTitle;

  /// No description provided for @deletePhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} photos?'**
  String deletePhotosTitle(int count);

  /// No description provided for @deletePhotoBody.
  ///
  /// In en, this message translates to:
  /// **'This removes it from the app. Copies saved in your phone gallery are not affected.'**
  String get deletePhotoBody;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @blurWarning.
  ///
  /// In en, this message translates to:
  /// **'This photo may be blurry. Retake?'**
  String get blurWarning;

  /// No description provided for @retake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get retake;

  /// No description provided for @lowLightWarning.
  ///
  /// In en, this message translates to:
  /// **'Low light. Turn on the flash or hold the phone steadier.'**
  String get lowLightWarning;

  /// No description provided for @mockLocation.
  ///
  /// In en, this message translates to:
  /// **'Location may be simulated'**
  String get mockLocation;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @filterByDate.
  ///
  /// In en, this message translates to:
  /// **'Filter by date'**
  String get filterByDate;

  /// No description provided for @noPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos yet'**
  String get noPhotos;

  /// No description provided for @sectionPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get sectionPhoto;

  /// No description provided for @photoQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get photoQuality;

  /// No description provided for @qualityMax.
  ///
  /// In en, this message translates to:
  /// **'Maximum'**
  String get qualityMax;

  /// No description provided for @qualityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get qualityBalanced;

  /// No description provided for @photoFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get photoFormat;

  /// No description provided for @formatHint.
  ///
  /// In en, this message translates to:
  /// **'HEIC is used on iOS only; Android saves JPEG.'**
  String get formatHint;

  /// No description provided for @extensions.
  ///
  /// In en, this message translates to:
  /// **'HDR / Night mode'**
  String get extensions;

  /// No description provided for @extensionsHint.
  ///
  /// In en, this message translates to:
  /// **'Use the phone\'s HDR or night processing when available.'**
  String get extensionsHint;

  /// No description provided for @sectionAntiBlur.
  ///
  /// In en, this message translates to:
  /// **'Anti-blur'**
  String get sectionAntiBlur;

  /// No description provided for @burst.
  ///
  /// In en, this message translates to:
  /// **'Burst of 3 (pick the sharpest)'**
  String get burst;

  /// No description provided for @burstHint.
  ///
  /// In en, this message translates to:
  /// **'Takes 3 shots and keeps the sharpest one.'**
  String get burstHint;

  /// No description provided for @burstOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get burstOff;

  /// No description provided for @burstAuto.
  ///
  /// In en, this message translates to:
  /// **'Low light'**
  String get burstAuto;

  /// No description provided for @burstOn.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get burstOn;

  /// No description provided for @captureWhenSteady.
  ///
  /// In en, this message translates to:
  /// **'Capture when steady'**
  String get captureWhenSteady;

  /// No description provided for @captureWhenSteadyHint.
  ///
  /// In en, this message translates to:
  /// **'Waits up to 1 second until the phone stops shaking.'**
  String get captureWhenSteadyHint;

  /// No description provided for @sectionWatermark.
  ///
  /// In en, this message translates to:
  /// **'Watermark'**
  String get sectionWatermark;

  /// No description provided for @watermarkEnabled.
  ///
  /// In en, this message translates to:
  /// **'Add watermark'**
  String get watermarkEnabled;

  /// No description provided for @editWatermark.
  ///
  /// In en, this message translates to:
  /// **'Edit watermark'**
  String get editWatermark;

  /// No description provided for @saveOriginal.
  ///
  /// In en, this message translates to:
  /// **'Also keep original'**
  String get saveOriginal;

  /// No description provided for @saveOriginalHint.
  ///
  /// In en, this message translates to:
  /// **'Keeps a copy without the watermark inside the app.'**
  String get saveOriginalHint;

  /// No description provided for @sectionApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get sectionApp;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefault;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About & privacy'**
  String get about;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'High-quality photos with time, place and notes stamped on.'**
  String get aboutTagline;

  /// No description provided for @privacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacyTitle;

  /// No description provided for @privacyBody.
  ///
  /// In en, this message translates to:
  /// **'All photos, locations and settings stay on your phone. The app has no ads, no analytics and no account. The only network request is an optional address lookup from coordinates.'**
  String get privacyBody;

  /// No description provided for @permCameraWhy.
  ///
  /// In en, this message translates to:
  /// **'Camera: to take photos.'**
  String get permCameraWhy;

  /// No description provided for @permLocationWhy.
  ///
  /// In en, this message translates to:
  /// **'Location: to stamp coordinates and address on photos. Optional.'**
  String get permLocationWhy;

  /// No description provided for @permPhotosWhy.
  ///
  /// In en, this message translates to:
  /// **'Photo library: to save photos to your gallery.'**
  String get permPhotosWhy;

  /// No description provided for @onb1Title.
  ///
  /// In en, this message translates to:
  /// **'Best possible photo quality'**
  String get onb1Title;

  /// No description provided for @onb1Body.
  ///
  /// In en, this message translates to:
  /// **'Photos are taken at the full resolution of your camera sensor.'**
  String get onb1Body;

  /// No description provided for @onb2Title.
  ///
  /// In en, this message translates to:
  /// **'Time, place and notes'**
  String get onb2Title;

  /// No description provided for @onb2Body.
  ///
  /// In en, this message translates to:
  /// **'Stamp date, time, GPS, address and your own notes directly on the photo.'**
  String get onb2Body;

  /// No description provided for @onb3Title.
  ///
  /// In en, this message translates to:
  /// **'Works offline'**
  String get onb3Title;

  /// No description provided for @onb3Body.
  ///
  /// In en, this message translates to:
  /// **'Everything is stored on your phone. No account, no tracking.'**
  String get onb3Body;

  /// No description provided for @onb4Title.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get onb4Title;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @grantAndStart.
  ///
  /// In en, this message translates to:
  /// **'Allow and start'**
  String get grantAndStart;

  /// No description provided for @fieldDateTime.
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get fieldDateTime;

  /// No description provided for @fieldTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get fieldTimezone;

  /// No description provided for @fieldCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Coordinates'**
  String get fieldCoordinates;

  /// No description provided for @fieldAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get fieldAddress;

  /// No description provided for @fieldAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get fieldAltitude;

  /// No description provided for @fieldCompass.
  ///
  /// In en, this message translates to:
  /// **'Compass'**
  String get fieldCompass;

  /// No description provided for @fieldNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get fieldNote;

  /// No description provided for @fieldProject.
  ///
  /// In en, this message translates to:
  /// **'Project name'**
  String get fieldProject;

  /// No description provided for @fieldAuthor.
  ///
  /// In en, this message translates to:
  /// **'Photographer name'**
  String get fieldAuthor;

  /// No description provided for @tplMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get tplMinimal;

  /// No description provided for @tplFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get tplFull;

  /// No description provided for @tplDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get tplDelivery;

  /// No description provided for @tplConstruction.
  ///
  /// In en, this message translates to:
  /// **'Construction site'**
  String get tplConstruction;

  /// No description provided for @tplAttendance.
  ///
  /// In en, this message translates to:
  /// **'Attendance'**
  String get tplAttendance;

  /// No description provided for @templates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get templates;

  /// No description provided for @fieldsOrder.
  ///
  /// In en, this message translates to:
  /// **'Fields and order'**
  String get fieldsOrder;

  /// No description provided for @texts.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get texts;

  /// No description provided for @dateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get dateFormat;

  /// No description provided for @timezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get timezone;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @opacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get opacity;

  /// No description provided for @bold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get bold;

  /// No description provided for @position.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get position;

  /// No description provided for @alignment.
  ///
  /// In en, this message translates to:
  /// **'Alignment'**
  String get alignment;

  /// No description provided for @textColor.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get textColor;

  /// No description provided for @backgroundColor.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get backgroundColor;

  /// No description provided for @posTopLeft.
  ///
  /// In en, this message translates to:
  /// **'Top left'**
  String get posTopLeft;

  /// No description provided for @posTopRight.
  ///
  /// In en, this message translates to:
  /// **'Top right'**
  String get posTopRight;

  /// No description provided for @posBottomLeft.
  ///
  /// In en, this message translates to:
  /// **'Bottom left'**
  String get posBottomLeft;

  /// No description provided for @posBottomRight.
  ///
  /// In en, this message translates to:
  /// **'Bottom right'**
  String get posBottomRight;

  /// No description provided for @posBottomCenter.
  ///
  /// In en, this message translates to:
  /// **'Bottom center'**
  String get posBottomCenter;

  /// No description provided for @logo.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get logo;

  /// No description provided for @sectionFileNaming.
  ///
  /// In en, this message translates to:
  /// **'File names'**
  String get sectionFileNaming;

  /// No description provided for @filePrefix.
  ///
  /// In en, this message translates to:
  /// **'File name prefix'**
  String get filePrefix;

  /// No description provided for @nameModeDateTime.
  ///
  /// In en, this message translates to:
  /// **'Date + time'**
  String get nameModeDateTime;

  /// No description provided for @nameModeCounter.
  ///
  /// In en, this message translates to:
  /// **'Counter'**
  String get nameModeCounter;

  /// No description provided for @exampleName.
  ///
  /// In en, this message translates to:
  /// **'Example: {name}'**
  String exampleName(String name);

  /// No description provided for @resetCounter.
  ///
  /// In en, this message translates to:
  /// **'Reset photo counter'**
  String get resetCounter;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @renameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename photo'**
  String get renameTitle;

  /// No description provided for @fileNameLabel.
  ///
  /// In en, this message translates to:
  /// **'File name'**
  String get fileNameLabel;

  /// No description provided for @renamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed'**
  String get renamed;

  /// No description provided for @renameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename'**
  String get renameFailed;

  /// No description provided for @aspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Frame ratio'**
  String get aspectRatio;

  /// No description provided for @timer.
  ///
  /// In en, this message translates to:
  /// **'Timer'**
  String get timer;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @quickOptions.
  ///
  /// In en, this message translates to:
  /// **'Quick options'**
  String get quickOptions;

  /// No description provided for @intervalShooting.
  ///
  /// In en, this message translates to:
  /// **'Interval shooting'**
  String get intervalShooting;

  /// No description provided for @intervalRunning.
  ///
  /// In en, this message translates to:
  /// **'Recording {count} shots'**
  String intervalRunning(int count);

  /// No description provided for @touchToShoot.
  ///
  /// In en, this message translates to:
  /// **'Touch screen to shoot'**
  String get touchToShoot;

  /// No description provided for @shutterSound.
  ///
  /// In en, this message translates to:
  /// **'Shutter sound'**
  String get shutterSound;

  /// No description provided for @gpsSearching.
  ///
  /// In en, this message translates to:
  /// **'Finding GPS...'**
  String get gpsSearching;

  /// No description provided for @gpsOk.
  ///
  /// In en, this message translates to:
  /// **'GPS ready'**
  String get gpsOk;

  /// No description provided for @font.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// No description provided for @fontSans.
  ///
  /// In en, this message translates to:
  /// **'Sans'**
  String get fontSans;

  /// No description provided for @fontSerif.
  ///
  /// In en, this message translates to:
  /// **'Serif'**
  String get fontSerif;

  /// No description provided for @fontMono.
  ///
  /// In en, this message translates to:
  /// **'Monospace'**
  String get fontMono;

  /// No description provided for @fontCondensed.
  ///
  /// In en, this message translates to:
  /// **'Condensed'**
  String get fontCondensed;

  /// No description provided for @fontRounded.
  ///
  /// In en, this message translates to:
  /// **'Rounded'**
  String get fontRounded;

  /// No description provided for @fontHandwriting.
  ///
  /// In en, this message translates to:
  /// **'Handwriting'**
  String get fontHandwriting;

  /// No description provided for @margin.
  ///
  /// In en, this message translates to:
  /// **'Margin'**
  String get margin;

  /// No description provided for @fieldSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get fieldSpeed;

  /// No description provided for @fieldIndex.
  ///
  /// In en, this message translates to:
  /// **'Photo number'**
  String get fieldIndex;

  /// No description provided for @chooseLogo.
  ///
  /// In en, this message translates to:
  /// **'Choose logo'**
  String get chooseLogo;

  /// No description provided for @removeLogo.
  ///
  /// In en, this message translates to:
  /// **'Remove logo'**
  String get removeLogo;

  /// No description provided for @inventoryReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Device inventory report'**
  String get inventoryReportTitle;

  /// No description provided for @devicesCount.
  ///
  /// In en, this message translates to:
  /// **'Total devices: {count}'**
  String devicesCount(int count);

  /// No description provided for @noPhotoFile.
  ///
  /// In en, this message translates to:
  /// **'Photo no longer available'**
  String get noPhotoFile;

  /// No description provided for @exportInventoryPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get exportInventoryPdf;

  /// No description provided for @minimap.
  ///
  /// In en, this message translates to:
  /// **'Mini-map'**
  String get minimap;

  /// No description provided for @minimapShow.
  ///
  /// In en, this message translates to:
  /// **'Stamp a small map on the photo'**
  String get minimapShow;

  /// No description provided for @minimapHint.
  ///
  /// In en, this message translates to:
  /// **'Needs location. Without downloaded map tiles a simple locator grid with a pin and north arrow is stamped.'**
  String get minimapHint;

  /// No description provided for @minimapOnline.
  ///
  /// In en, this message translates to:
  /// **'Download OpenStreetMap tiles'**
  String get minimapOnline;

  /// No description provided for @minimapOnlineHint.
  ///
  /// In en, this message translates to:
  /// **'Pre-loads the map while the preview is open (your coordinates are sent to OpenStreetMap). Off: fully offline.'**
  String get minimapOnlineHint;

  /// No description provided for @deviceLogs.
  ///
  /// In en, this message translates to:
  /// **'Device Excel files'**
  String get deviceLogs;

  /// No description provided for @noDeviceLogs.
  ///
  /// In en, this message translates to:
  /// **'No files yet. Scan device info, then add it to Excel.'**
  String get noDeviceLogs;

  /// No description provided for @rowsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} rows'**
  String rowsCount(int count);

  /// No description provided for @deleteLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteLogTitle(String name);

  /// No description provided for @deleteLogBody.
  ///
  /// In en, this message translates to:
  /// **'All logged rows will be removed. Photos are not affected.'**
  String get deleteLogBody;

  /// No description provided for @scanAfterCapture.
  ///
  /// In en, this message translates to:
  /// **'Scan device info after each photo'**
  String get scanAfterCapture;

  /// No description provided for @skipScan.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipScan;

  /// No description provided for @addAndNext.
  ///
  /// In en, this message translates to:
  /// **'Add and shoot next'**
  String get addAndNext;

  /// No description provided for @scanInfo.
  ///
  /// In en, this message translates to:
  /// **'Scan device info'**
  String get scanInfo;

  /// No description provided for @scanInfoShort.
  ///
  /// In en, this message translates to:
  /// **'Scan device'**
  String get scanInfoShort;

  /// No description provided for @scanning.
  ///
  /// In en, this message translates to:
  /// **'Reading text from the photo...'**
  String get scanning;

  /// No description provided for @serialNumber.
  ///
  /// In en, this message translates to:
  /// **'Serial number (S/N)'**
  String get serialNumber;

  /// No description provided for @macAddress.
  ///
  /// In en, this message translates to:
  /// **'MAC address'**
  String get macAddress;

  /// No description provided for @deviceModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get deviceModel;

  /// No description provided for @noteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteLabel;

  /// No description provided for @addToExcel.
  ///
  /// In en, this message translates to:
  /// **'Add to Excel'**
  String get addToExcel;

  /// No description provided for @shareExcel.
  ///
  /// In en, this message translates to:
  /// **'Share Excel file'**
  String get shareExcel;

  /// No description provided for @rescan.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get rescan;

  /// No description provided for @rawText.
  ///
  /// In en, this message translates to:
  /// **'Recognised text'**
  String get rawText;

  /// No description provided for @scanNothing.
  ///
  /// In en, this message translates to:
  /// **'Could not read a serial, MAC or model. You can type them in.'**
  String get scanNothing;

  /// No description provided for @aiVerify.
  ///
  /// In en, this message translates to:
  /// **'Check with AI (Gemini)'**
  String get aiVerify;

  /// No description provided for @aiKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Gemini API key'**
  String get aiKeyTitle;

  /// No description provided for @aiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Paste your key from Google AI Studio'**
  String get aiKeyHint;

  /// No description provided for @aiKeyPrivacy.
  ///
  /// In en, this message translates to:
  /// **'While a key is saved, each scan first sends only the recognised text to Google; if that is unclear it also sends the label photo (downscaled). Remove the key to turn this off. The key stays on this phone.'**
  String get aiKeyPrivacy;

  /// No description provided for @aiErrKey.
  ///
  /// In en, this message translates to:
  /// **'The API key is missing or was rejected.'**
  String get aiErrKey;

  /// No description provided for @aiErrQuota.
  ///
  /// In en, this message translates to:
  /// **'Gemini quota reached. Try again later.'**
  String get aiErrQuota;

  /// No description provided for @aiErrNetwork.
  ///
  /// In en, this message translates to:
  /// **'Could not reach Gemini (no connection?).'**
  String get aiErrNetwork;

  /// No description provided for @aiErrParse.
  ///
  /// In en, this message translates to:
  /// **'Gemini returned an unreadable answer.'**
  String get aiErrParse;

  /// No description provided for @aiDone.
  ///
  /// In en, this message translates to:
  /// **'Filled in from AI. Please check against the label.'**
  String get aiDone;

  /// No description provided for @aiOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline: saved from on-device reading. AI will double-check automatically when you are online.'**
  String get aiOffline;

  /// No description provided for @aiPendingChip.
  ///
  /// In en, this message translates to:
  /// **'Waiting for AI check'**
  String get aiPendingChip;

  /// No description provided for @addedToExcel.
  ///
  /// In en, this message translates to:
  /// **'Added to Excel ({count} rows)'**
  String addedToExcel(int count);

  /// No description provided for @duplicateSerial.
  ///
  /// In en, this message translates to:
  /// **'Note: this serial number is already in the list.'**
  String get duplicateSerial;

  /// No description provided for @excelFileHint.
  ///
  /// In en, this message translates to:
  /// **'File: {name} ({count} rows)'**
  String excelFileHint(String name, int count);

  /// No description provided for @colIndex.
  ///
  /// In en, this message translates to:
  /// **'No.'**
  String get colIndex;

  /// No description provided for @colTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get colTime;

  /// No description provided for @colLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get colLatitude;

  /// No description provided for @colLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get colLongitude;

  /// No description provided for @colAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get colAddress;

  /// No description provided for @colPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get colPhoto;

  /// No description provided for @loggedRows.
  ///
  /// In en, this message translates to:
  /// **'Logged rows'**
  String get loggedRows;

  /// No description provided for @profiles.
  ///
  /// In en, this message translates to:
  /// **'Profiles (site, deliveries...)'**
  String get profiles;

  /// No description provided for @newProfile.
  ///
  /// In en, this message translates to:
  /// **'Save as new profile'**
  String get newProfile;

  /// No description provided for @profileName.
  ///
  /// In en, this message translates to:
  /// **'Profile name'**
  String get profileName;

  /// No description provided for @profileHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to switch, long-press to rename or delete. Watermark edits are saved into the active profile.'**
  String get profileHint;

  /// No description provided for @quickNotes.
  ///
  /// In en, this message translates to:
  /// **'Quick notes'**
  String get quickNotes;

  /// No description provided for @addQuickNote.
  ///
  /// In en, this message translates to:
  /// **'Add to quick notes'**
  String get addQuickNote;

  /// No description provided for @quickNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to fill, long-press to remove. Use the keyboard microphone for voice input.'**
  String get quickNotesHint;

  /// No description provided for @logoWithText.
  ///
  /// In en, this message translates to:
  /// **'With text'**
  String get logoWithText;

  /// No description provided for @logoTopLeft.
  ///
  /// In en, this message translates to:
  /// **'Top left'**
  String get logoTopLeft;

  /// No description provided for @logoTopRight.
  ///
  /// In en, this message translates to:
  /// **'Top right'**
  String get logoTopRight;

  /// No description provided for @logoBottomLeft.
  ///
  /// In en, this message translates to:
  /// **'Bottom left'**
  String get logoBottomLeft;

  /// No description provided for @logoBottomRight.
  ///
  /// In en, this message translates to:
  /// **'Bottom right'**
  String get logoBottomRight;

  /// No description provided for @logoCenter.
  ///
  /// In en, this message translates to:
  /// **'Centre (faint)'**
  String get logoCenter;

  /// No description provided for @logoTiled.
  ///
  /// In en, this message translates to:
  /// **'Tiled (anti-copy)'**
  String get logoTiled;

  /// No description provided for @logoSize.
  ///
  /// In en, this message translates to:
  /// **'Logo size'**
  String get logoSize;

  /// No description provided for @logoOpacity.
  ///
  /// In en, this message translates to:
  /// **'Logo opacity'**
  String get logoOpacity;

  /// No description provided for @sizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sizeLabel;

  /// No description provided for @ntpTitle.
  ///
  /// In en, this message translates to:
  /// **'Network time (NTP)'**
  String get ntpTitle;

  /// No description provided for @ntpHint.
  ///
  /// In en, this message translates to:
  /// **'Correct the stamped time using an internet time server. Needs a connection only to sync, shooting stays offline.'**
  String get ntpHint;

  /// No description provided for @sha256Label.
  ///
  /// In en, this message translates to:
  /// **'SHA-256 of original'**
  String get sha256Label;

  /// No description provided for @hashCopied.
  ///
  /// In en, this message translates to:
  /// **'Hash copied'**
  String get hashCopied;

  /// No description provided for @exportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF report'**
  String get exportPdf;

  /// No description provided for @pdfReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo report'**
  String get pdfReportTitle;

  /// No description provided for @pdfGenerating.
  ///
  /// In en, this message translates to:
  /// **'Creating PDF…'**
  String get pdfGenerating;

  /// No description provided for @pdfFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the PDF'**
  String get pdfFailed;

  /// No description provided for @pdfNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'Select at least one photo (videos are skipped)'**
  String get pdfNoPhotos;

  /// No description provided for @pdfPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String pdfPageOf(int page, int total);

  /// No description provided for @pdfGeneratedAt.
  ///
  /// In en, this message translates to:
  /// **'Generated {time}'**
  String pdfGeneratedAt(String time);

  /// No description provided for @tplInspection.
  ///
  /// In en, this message translates to:
  /// **'Inspection / QC'**
  String get tplInspection;

  /// No description provided for @tplRealEstate.
  ///
  /// In en, this message translates to:
  /// **'Real estate'**
  String get tplRealEstate;

  /// No description provided for @tplSecurity.
  ///
  /// In en, this message translates to:
  /// **'Patrol / security'**
  String get tplSecurity;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'New version {version} available'**
  String updateAvailable(String version);

  /// No description provided for @downloadUpdate.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get downloadUpdate;

  /// No description provided for @releaseNotes.
  ///
  /// In en, this message translates to:
  /// **'What is new'**
  String get releaseNotes;

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'You have the latest version'**
  String get upToDate;

  /// No description provided for @updateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check (no connection?)'**
  String get updateCheckFailed;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// No description provided for @updateCheckNote.
  ///
  /// In en, this message translates to:
  /// **'Only contacts GitHub when you tap the button. Nothing is sent about you.'**
  String get updateCheckNote;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
