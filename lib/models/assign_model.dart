class AssignModel {
  final int id;
  final String name;

  AssignModel({
    required this.id,
    required this.name,
  });

  factory AssignModel.fromJson(Map<String, dynamic> json) {
    return AssignModel(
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

  AssignModel copyWith({
    int? id,
    String? name,
  }) {
    return AssignModel(
      id: id ?? this.id,
      name: name ?? this.name,
    );
  }
}
