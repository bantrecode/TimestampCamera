/// Failure categories surfaced to the UI (mapped to localized strings).
enum FailureCode {
  permissionDenied,
  cameraBusy,
  outOfMemory,
  captureFailed,
  watermarkFailed,
  saveFailed,
  recordTooShort,
  notFound,
  unknown,
}

class Failure {
  const Failure(this.code, [this.detail]);
  final FailureCode code;
  final String? detail;

  @override
  String toString() => 'Failure($code, $detail)';
}

/// Success-or-failure value; exceptions never cross layer boundaries.
sealed class Result<T> {
  const Result();

  R when<R>({required R Function(T value) ok, required R Function(Failure failure) err}) {
    final self = this;
    return switch (self) {
      Ok<T>() => ok(self.value),
      Err<T>() => err(self.failure),
    };
  }

  T? get valueOrNull => switch (this) {
        Ok<T>(:final value) => value,
        Err<T>() => null,
      };

  Failure? get failureOrNull => switch (this) {
        Ok<T>() => null,
        Err<T>(:final failure) => failure,
      };

  bool get isOk => this is Ok<T>;
}

class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;
}

/// Runs [body] and converts thrown errors into [Err].
Future<Result<T>> guardResult<T>(Future<T> Function() body, {FailureCode code = FailureCode.unknown}) async {
  try {
    return Ok(await body());
  } catch (e) {
    final text = e.toString().toLowerCase();
    if (text.contains('permission')) return Err(Failure(FailureCode.permissionDenied, e.toString()));
    if (text.contains('busy') || text.contains('in use') || text.contains('camera_in_use')) {
      return Err(Failure(FailureCode.cameraBusy, e.toString()));
    }
    if (text.contains('outofmemory') || text.contains('no space') || text.contains('enospc')) {
      return Err(Failure(FailureCode.outOfMemory, e.toString()));
    }
    return Err(Failure(code, e.toString()));
  }
}
