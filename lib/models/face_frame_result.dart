class FaceFrameResult {
  const FaceFrameResult({
    required this.frameNumber,
    required this.isLive,
    required this.liveProbability,
    required this.spoofProbability,
    required this.faceSimilarity,
    required this.faceVerified,
    required this.frameVerified,
    this.error,
  });

  final int frameNumber;
  final bool? isLive;
  final double? liveProbability;
  final double? spoofProbability;
  final double? faceSimilarity;
  final bool faceVerified;
  final bool frameVerified;
  final String? error;

  factory FaceFrameResult.fromJson(Map<String, dynamic> json) {
    final liveness = _asMap(json['liveness']);
    final faceRecognition = _asMap(json['face_recognition']);
    final isLive = liveness['is_live'] == true;
    final faceVerified = faceRecognition['verified'] == true;

    return FaceFrameResult(
      frameNumber: _asInt(json['frame']) ?? 0,
      isLive: liveness['is_live'] is bool ? isLive : null,
      liveProbability: _asDouble(liveness['live_probability']),
      spoofProbability: _asDouble(liveness['spoof_probability']),
      faceSimilarity: _asDouble(faceRecognition['similarity']),
      faceVerified: faceVerified,
      // Treat all three backend signals as required; an inconsistent response
      // cannot turn a liveness or identity failure into a successful frame.
      frameVerified: json['frame_verified'] == true && isLive && faceVerified,
      error: json['error']?.toString(),
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};

  static double? _asDouble(dynamic value) =>
      value is num ? value.toDouble() : null;

  static int? _asInt(dynamic value) => value is num ? value.toInt() : null;
}

bool isAttendanceVerified({
  required bool backendVerified,
  required List<FaceFrameResult> frames,
  required int requiredSuccessfulFrames,
}) {
  return backendVerified &&
      frames.isNotEmpty &&
      frames.length <= 5 &&
      requiredSuccessfulFrames > 0 &&
      requiredSuccessfulFrames <= frames.length &&
      frames.where((frame) => frame.frameVerified).length >=
          requiredSuccessfulFrames;
}
