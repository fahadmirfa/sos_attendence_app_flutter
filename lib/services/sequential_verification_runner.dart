/*
 * Is class ka maqsad verification attempts ka final result return karna hai.
 */
class SequentialVerificationOutcome<T> {
  /*
   * Is constructor ka maqsad attempts, status aur last response ko jama karna hai.
   */
  const SequentialVerificationOutcome({
    required this.attemptsUsed,
    required this.verified,
    required this.cancelled,
    this.lastResponse,
  });

  final int attemptsUsed;
  final bool verified;
  final bool cancelled;
  final T? lastResponse;
}

/*
 * Is class ka maqsad camera captures aur verification requests ko sequence mein chalana hai.
 */
class SequentialVerificationRunner {
  /*
   * Is function ka maqsad limit tak verify karna aur har image ko baad mein clean karna hai.
   */
  Future<SequentialVerificationOutcome<T>> run<Image, T>({
    required int maxAttempts,
    required bool Function() isCancelled,
    required Future<Image> Function(int attempt) capture,
    required Future<T> Function(int attempt, Image image) verify,
    required Future<void> Function(Image image) cleanup,
    required bool Function(T response) isVerified,
    void Function(int attempt)? onAttempt,
  }) async {
    if (maxAttempts < 1) {
      throw ArgumentError.value(
        maxAttempts,
        'maxAttempts',
        'Must be positive.',
      );
    }

    T? lastResponse;
    var attemptsUsed = 0;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      if (isCancelled()) {
        return SequentialVerificationOutcome(
          attemptsUsed: attemptsUsed,
          verified: false,
          cancelled: true,
          lastResponse: lastResponse,
        );
      }

      onAttempt?.call(attempt);
      final image = await capture(attempt);
      attemptsUsed = attempt;
      try {
        if (isCancelled()) {
          return SequentialVerificationOutcome(
            attemptsUsed: attemptsUsed,
            verified: false,
            cancelled: true,
            lastResponse: lastResponse,
          );
        }

        final response = await verify(attempt, image);
        lastResponse = response;
        if (isCancelled()) {
          return SequentialVerificationOutcome(
            attemptsUsed: attemptsUsed,
            verified: false,
            cancelled: true,
            lastResponse: response,
          );
        }
        if (isVerified(response)) {
          return SequentialVerificationOutcome(
            attemptsUsed: attemptsUsed,
            verified: true,
            cancelled: false,
            lastResponse: response,
          );
        }
      } finally {
        await cleanup(image);
      }
    }

    return SequentialVerificationOutcome(
      attemptsUsed: attemptsUsed,
      verified: false,
      cancelled: isCancelled(),
      lastResponse: lastResponse,
    );
  }
}
