import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sos_attendence_app/services/sequential_verification_runner.dart';

void main() {
  late SequentialVerificationRunner runner;

  setUp(() {
    runner = SequentialVerificationRunner();
  });

  test('first image passes and stops after one request', () async {
    final events = <String>[];
    final outcome = await runner.run<int, bool>(
      maxAttempts: 5,
      isCancelled: () => false,
      capture: (attempt) async {
        events.add('capture$attempt');
        return attempt;
      },
      verify: (attempt, image) async {
        events.add('verify$attempt:$image');
        return true;
      },
      cleanup: (image) async => events.add('cleanup$image'),
      isVerified: (verified) => verified,
    );

    expect(outcome.verified, isTrue);
    expect(outcome.attemptsUsed, 1);
    expect(events, ['capture1', 'verify1:1', 'cleanup1']);
  });

  test('waits for first response before second capture and stops on pass', () async {
    final events = <String>[];
    final outcome = await runner.run<int, bool>(
      maxAttempts: 5,
      isCancelled: () => false,
      capture: (attempt) async {
        events.add('capture$attempt');
        return attempt;
      },
      verify: (attempt, image) async {
        events.add('verify$attempt:start');
        await Future<void>.delayed(Duration.zero);
        events.add('verify$attempt:response');
        return attempt == 2;
      },
      cleanup: (image) async => events.add('cleanup$image'),
      isVerified: (verified) => verified,
    );

    expect(outcome.verified, isTrue);
    expect(outcome.attemptsUsed, 2);
    expect(events, [
      'capture1',
      'verify1:start',
      'verify1:response',
      'cleanup1',
      'capture2',
      'verify2:start',
      'verify2:response',
      'cleanup2',
    ]);
  });

  test('stops after configured five unsuccessful attempts', () async {
    var captureCount = 0;
    var requestCount = 0;
    var cleanupCount = 0;
    final outcome = await runner.run<int, bool>(
      maxAttempts: 5,
      isCancelled: () => false,
      capture: (attempt) async {
        captureCount++;
        return attempt;
      },
      verify: (attempt, image) async {
        requestCount++;
        return false;
      },
      cleanup: (image) async => cleanupCount++,
      isVerified: (verified) => verified,
    );

    expect(outcome.verified, isFalse);
    expect(outcome.attemptsUsed, 5);
    expect(captureCount, 5);
    expect(requestCount, 5);
    expect(cleanupCount, 5);
  });

  test('timeout cleans up once and never resends the same image', () async {
    var requestCount = 0;
    var cleanupCount = 0;
    await expectLater(
      runner.run<int, bool>(
        maxAttempts: 5,
        isCancelled: () => false,
        capture: (attempt) async => attempt,
        verify: (attempt, image) async {
          requestCount++;
          throw TimeoutException('request timed out');
        },
        cleanup: (image) async => cleanupCount++,
        isVerified: (verified) => verified,
      ),
      throwsA(isA<TimeoutException>()),
    );

    expect(requestCount, 1);
    expect(cleanupCount, 1);
  });

  test('cancellation after response prevents another capture', () async {
    var cancelled = false;
    var captureCount = 0;
    var requestCount = 0;
    var cleanupCount = 0;
    final outcome = await runner.run<int, bool>(
      maxAttempts: 5,
      isCancelled: () => cancelled,
      capture: (attempt) async {
        captureCount++;
        return attempt;
      },
      verify: (attempt, image) async {
        requestCount++;
        cancelled = true;
        return false;
      },
      cleanup: (image) async => cleanupCount++,
      isVerified: (verified) => verified,
    );

    expect(outcome.cancelled, isTrue);
    expect(captureCount, 1);
    expect(requestCount, 1);
    expect(cleanupCount, 1);
  });
}
