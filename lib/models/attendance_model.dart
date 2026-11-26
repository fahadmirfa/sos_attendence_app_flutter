/*
 * Is model ka maqsad attendance record ki tamam values ko ek jagah rakhna hai.
 */
class AttendanceModel {
  final String date;
  final String checkInTime;
  final String checkInBuilding;
  final String checkOutTime;
  final String checkOutBuilding;

  /*
   * Is constructor ka maqsad required attendance fields ke saath record banana hai.
   */
  AttendanceModel({
    required this.date,
    required this.checkInTime,
    required this.checkInBuilding,
    required this.checkOutTime,
    required this.checkOutBuilding,
  });

  /*
   * Is factory ka maqsad JSON data se attendance record tayar karna hai.
   */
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
