import '../../../core/result/result.dart';
import '../../../l10n/app_localizations.dart';

String failureText(AppLocalizations l, Failure? f) => switch (f?.code) {
      FailureCode.permissionDenied => l.errPermission,
      FailureCode.cameraBusy => l.errCameraBusy,
      FailureCode.outOfMemory => l.errOutOfMemory,
      FailureCode.captureFailed => l.errCapture,
      FailureCode.watermarkFailed => l.errWatermark,
      FailureCode.saveFailed => l.errSave,
      FailureCode.recordTooShort => l.errRecordTooShort,
      FailureCode.notFound => l.errNotFound,
      _ => l.errUnknown,
    };
