class LeadModel {
  final int id;
  final String name;
  final String email;
  final dynamic phone;
  final String salesperson;

  LeadModel({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.salesperson,
  });

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    return LeadModel(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      phone: json['phone'],
      salesperson: json['salesperson'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'salesperson': salesperson,
    };
  }
}
