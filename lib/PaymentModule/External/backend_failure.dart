/// A failed call to the trusted backend, mapped from the callable error code so that view models
/// never depend on the Firebase SDK. Pure Dart.
enum BackendFailureKind {
  unauthenticated,
  permissionDenied,
  notFound,
  failedPrecondition,
  invalidArgument,
  alreadyExists,
  unavailable,
  unknown,
}

class BackendFailure implements Exception {
  const BackendFailure(this.kind, [this.message]);

  /// [code] is the `FirebaseFunctionsException.code` string (for example `permission-denied`).
  factory BackendFailure.fromCode(String code, [String? message]) => BackendFailure(
        switch (code) {
          'unauthenticated' => BackendFailureKind.unauthenticated,
          'permission-denied' => BackendFailureKind.permissionDenied,
          'not-found' => BackendFailureKind.notFound,
          'failed-precondition' => BackendFailureKind.failedPrecondition,
          'invalid-argument' => BackendFailureKind.invalidArgument,
          'already-exists' => BackendFailureKind.alreadyExists,
          'unavailable' || 'deadline-exceeded' || 'internal' => BackendFailureKind.unavailable,
          _ => BackendFailureKind.unknown,
        },
        message,
      );

  final BackendFailureKind kind;

  /// The server's message. Show it only where it is meant for users; the stable key is [errorKey].
  final String? message;

  /// functions/src/gateway.ts refuses with this text until a payment gateway is configured.
  bool get isGatewayNotConfigured =>
      kind == BackendFailureKind.failedPrecondition && (message?.contains('No payment gateway') ?? false);

  /// Stable key for the UI to translate.
  String get errorKey => isGatewayNotConfigured ? 'gateway_not_configured' : kind.name;

  @override
  String toString() => 'BackendFailure(${kind.name}: $message)';
}
