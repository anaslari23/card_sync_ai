class ActivityModel {
  final int id;
  final String name;

  ActivityModel({
    required this.id,
    required this.name,
  });

  factory ActivityModel.fromJson(Map<String, dynamic> json) {
    return ActivityModel(
      id: json['id'] as int,
      name: json['name'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
    };
  }

  ActivityModel copyWith({
    int? id,
    String? name,
  }) {
    return ActivityModel(
      id: id ?? this.id,
      name: name ?? this.name,
    );
  }
}
