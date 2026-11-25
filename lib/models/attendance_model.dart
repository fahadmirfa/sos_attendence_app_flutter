
class AttendanceModel {
  final String date;
  final String checkInTime;
  final String checkInBuilding;
  final String checkOutTime;
  final String checkOutBuilding;

  AttendanceModel({
    required this.date,
    required this.checkInTime,
    required this.checkInBuilding,
    required this.checkOutTime,
    required this.checkOutBuilding,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      date: json['date'] ?? '',
      checkInTime: json['checkInTime'] ?? '',
      checkInBuilding: json['checkInBuilding'] ?? '',
      checkOutTime: json['checkOutTime'] ?? '',
      checkOutBuilding: json['checkOutBuilding'] ?? '',
    );
  }
}
