class AttendanceSubmissionResult {
  const AttendanceSubmissionResult({
    required this.isSuccess,
    required this.title,
    required this.message,
  });

  final bool isSuccess;
  final String title;
  final String message;
}
