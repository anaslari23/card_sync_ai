class LoginCredentialModel {
  final String db;
  final String email;
  final String password;
  final String token;
  final String geminiApi;
  final int userId;
  final String name;
  final String baseUrl;
  final String urlScheme;

  LoginCredentialModel({
    required this.db,
    required this.email,
    required this.password,
    required this.token,
    required this.geminiApi,
    required this.userId,
    required this.name,
    required this.baseUrl,
    required this.urlScheme,
  });

  /// Get the full base URL (scheme + baseUrl)
  String get fullBaseUrl => '$urlScheme://$baseUrl';

  /// Get the full API base URL with /api/ endpoint
  String get fullApiBaseUrl => '$fullBaseUrl/api/';

  Map<String, dynamic> toJson() {
    return {
      'db': db,
      'email': email,
      'password': password,
      'token': token,
      'gemini_api': geminiApi,
      'user_id': userId,
      'name': name,
      'base_url': baseUrl,
      'url_scheme': urlScheme,
    };
  }

  factory LoginCredentialModel.fromJson(Map<String, dynamic> json) {
    return LoginCredentialModel(
      db: json['db'],
      email: json['email'],
      password: json['password'],
      token: json['token'],
      geminiApi: json['gemini_api'] ?? '',
      userId: json['user_id'],
      name: json['name'],
      baseUrl: json['base_url'] ?? '',
      urlScheme: json['url_scheme'] ?? 'http',
    );
  }
}
