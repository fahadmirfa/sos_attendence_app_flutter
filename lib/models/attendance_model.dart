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
    String textValue(Object? value) => value?.toString() ?? '';

    final checkInOfficeName = textValue(
      json['checkin_office_name'] ?? json['company_office_name'],
    );
    final checkOutOfficeName = textValue(
      json['checkout_office_name'] ?? json['company_office_name'],
    );
    return AttendanceModel(
      date: textValue(json['date'] ?? json['checkin_date']),
      checkInTime: textValue(json['checkin_time'] ?? json['checkInTime']),
      checkInBuilding: checkInOfficeName.isNotEmpty
          ? checkInOfficeName
          : textValue(json['checkInBuilding']),
      checkOutTime: textValue(json['checkout_time'] ?? json['checkOutTime']),
      checkOutBuilding: checkOutOfficeName.isNotEmpty
          ? checkOutOfficeName
          : textValue(json['checkOutBuilding']),
    );
  }
}
