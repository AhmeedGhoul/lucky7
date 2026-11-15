enum Role {
  vpFinance('VP_FINANCE'),
  financeManager('FINANCE_MANAGER'),

  /// V15: read-only. Sees everything, changes nothing.
  viewer('VIEWER');

  const Role(this.apiValue);
  final String apiValue;

  static Role fromApi(String value) => Role.values.firstWhere(
    (r) => r.apiValue == value,
    orElse: () => throw FormatException('Unknown role', value),
  );
}

class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.personId,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    email: json['email'] as String,
    fullName: json['fullName'] as String,
    role: Role.fromApi(json['role'] as String),
    personId: json['personId'] as String?,
  );

  final String id;
  final String email;
  final String fullName;
  final Role role;
  final String? personId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'fullName': fullName,
    'role': role.apiValue,
    'personId': personId,
  };

  bool get isVp => role == Role.vpFinance;

  /// False for a Viewer (V15): the app shows no button that changes data.
  bool get canEdit => role != Role.viewer;
}
