import 'package:flutter_test/flutter_test.dart';
import 'package:sos_attendence_app/models/face_frame_result.dart';

/*
 * Is function ka maqsad face frame parsing aur attendance rules test karna hai.
 */
void main() {
  /*
   * Yeh test frame probabilities aur liveness plus identity requirements check karta hai.
   */
  test('parses frame probabilities and requires liveness and identity', () {
    final frame = FaceFrameResult.fromJson({
      'frame': 2,
      'liveness': {
        'is_live': true,
        'live_probability': 0.91,
        'spoof_probability': 0.09,
      },
      'face_recognition': {'verified': true, 'similarity': 0.72},
      'frame_verified': true,
    });

    expect(frame.frameNumber, 2);
    expect(frame.liveProbability, 0.91);
    expect(frame.spoofProbability, 0.09);
    expect(frame.faceSimilarity, 0.72);
    expect(frame.frameVerified, isTrue);
  });

  /*
   * Yeh test ensure karta hai ke liveness fail ho to frame reject hota hai.
   */
  test('does not pass a frame when liveness fails', () {
    final frame = FaceFrameResult.fromJson({
      'frame': 1,
      'liveness': {
        'is_live': false,
        'live_probability': 0.2,
        'spoof_probability': 0.8,
      },
      'face_recognition': {'verified': true, 'similarity': 0.9},
      'frame_verified': true,
    });

    expect(frame.frameVerified, isFalse);
  });

  /*
   * Yeh test ensure karta hai ke identity mismatch par frame pass nahi hota.
   */
  test('does not pass a frame when face identity fails', () {
    final frame = FaceFrameResult.fromJson({
      'frame': 1,
      'liveness': {
        'is_live': true,
        'live_probability': 0.99,
        'spoof_probability': 0.01,
      },
      'face_recognition': {'verified': false, 'similarity': 0.1},
      'frame_verified': true,
    });

    expect(frame.frameVerified, isFalse);
  });

  /*
   * Yeh test missing JSON fields ko safe defaults ke sath parse karta hai.
   */
  test('handles missing per-frame values safely', () {
    final frame = FaceFrameResult.fromJson({'frame': 3});

    expect(frame.frameNumber, 3);
    expect(frame.liveProbability, isNull);
    expect(frame.faceSimilarity, isNull);
    expect(frame.frameVerified, isFalse);
  });

  /*
   * Yeh test required passing frames ki threshold verify karta hai.
   */
  test('allows registered employee when four of five frames pass', () {
    final frames = List.generate(
      5,
      (index) => FaceFrameResult(
        frameNumber: index + 1,
        isLive: true,
        liveProbability: 0.95,
        spoofProbability: 0.05,
        faceSimilarity: 0.8,
        faceVerified: true,
        frameVerified: index < 4,
      ),
    );

    expect(
      isAttendanceVerified(
        backendVerified: true,
        frames: frames,
        requiredSuccessfulFrames: 4,
      ),
      isTrue,
    );
  });

  /*
   * Yeh test single attempt ko tabhi pass karta hai jab dono checks pass hon.
   */
  test('accepts a single attempt only when identity and liveness pass', () {
    final frame = FaceFrameResult.fromJson({
      'frame': 1,
      'liveness': {'is_live': true, 'live_probability': 0.9},
      'face_recognition': {'verified': true, 'similarity': 0.8},
      'frame_verified': true,
    });

    expect(
      isAttendanceVerified(
        backendVerified: true,
        frames: [frame],
        requiredSuccessfulFrames: 1,
      ),
      isTrue,
    );
    expect(
      isAttendanceVerified(
        backendVerified: false,
        frames: [frame],
        requiredSuccessfulFrames: 1,
      ),
      isFalse,
    );
  });

  /*
   * Yeh test doosre shakhs ki live frames ko attendance ke liye reject karta hai.
   */
  test('rejects another person even when all frames are live', () {
    final frames = List.generate(
      5,
      (index) => FaceFrameResult(
        frameNumber: index + 1,
        isLive: true,
        liveProbability: 0.95,
        spoofProbability: 0.05,
        faceSimilarity: 0.1,
        faceVerified: false,
        frameVerified: false,
      ),
    );

    expect(
      isAttendanceVerified(
        backendVerified: false,
        frames: frames,
        requiredSuccessfulFrames: 4,
      ),
      isFalse,
    );
  });

  /*
   * Yeh test identity match ke bawajood spoof frames reject karta hai.
   */
  test('rejects spoof frames even with an identity match', () {
    final frames = List.generate(
      5,
      (index) => FaceFrameResult(
        frameNumber: index + 1,
        isLive: false,
        liveProbability: 0.1,
        spoofProbability: 0.9,
        faceSimilarity: 0.95,
        faceVerified: true,
        frameVerified: false,
      ),
    );

    expect(
      isAttendanceVerified(
        backendVerified: true,
        frames: frames,
        requiredSuccessfulFrames: 4,
      ),
      isFalse,
    );
  });
}
