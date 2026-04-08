import '../constants/field_const.dart';

class ScheduleFormModel {
  String activityType;
  DateTime dueDate;
  String summary;
  String assignedTo;
  String assignedToId;
  String note;

  ScheduleFormModel({
    required this.activityType,
    required this.dueDate,
    required this.summary,
    required this.assignedTo,
    required this.assignedToId,
    required this.note,
  });

  Map<String, dynamic> toJson() {
    return {
      FieldConst.activityName: activityType,
      FieldConst.dueDate: dueDate.toIso8601String(),
      FieldConst.summary: summary,
      FieldConst.assignTo: assignedTo,
      FieldConst.assignToId: assignedToId,
      FieldConst.note: note,
    };
  }

  factory ScheduleFormModel.fromJson(Map<String, dynamic> json) {
    return ScheduleFormModel(
      activityType: json[FieldConst.activityName] ?? '',
      dueDate: json[FieldConst.dueDate] != null
          ? DateTime.parse(json[FieldConst.dueDate])
          : DateTime.now(),
      summary: json[FieldConst.summary] ?? '',
      assignedTo: json[FieldConst.assignTo] ?? '',
      assignedToId: json[FieldConst.assignToId] ?? '',
      note: json[FieldConst.note] ?? '',
    );
  }
}
