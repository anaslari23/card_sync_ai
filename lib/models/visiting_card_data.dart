class VisitingCardData {
  final String? name;
  final String? designation;
  final String? phone;
  final String? email;
  final String? company;
  final String? website;
  final String? address;
  final String rawText;

  const VisitingCardData({
    this.name,
    this.designation,
    this.phone,
    this.email,
    this.company,
    this.website,
    this.address,
    required this.rawText,
  });

  @override
  String toString() => 'Name: $name\nDesignation: $designation\nPhone: $phone\n'
      'Email: $email\nCompany: $company\nWebsite: $website\nAddress: $address';
}
