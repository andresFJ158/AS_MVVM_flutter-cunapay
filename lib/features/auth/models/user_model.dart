/// Modelo de usuario
class UserModel {
  final String id;
  final String email;
  final String? firstName;
  final String? lastName;
  final String? bankAccountNumber;
  final String? bankEntity;

  UserModel({
    required this.id,
    required this.email,
    this.firstName,
    this.lastName,
    this.bankAccountNumber,
    this.bankEntity,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? json['userId']?.toString() ?? '',
      email: json['email'] ?? '',
      firstName: json['firstName'],
      lastName: json['lastName'],
      bankAccountNumber: json['bankAccountNumber'],
      bankEntity: json['bankEntity'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      if (firstName != null) 'firstName': firstName,
      if (lastName != null) 'lastName': lastName,
      if (bankAccountNumber != null) 'bankAccountNumber': bankAccountNumber,
      if (bankEntity != null) 'bankEntity': bankEntity,
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? firstName,
    String? lastName,
    String? bankAccountNumber,
    String? bankEntity,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankEntity: bankEntity ?? this.bankEntity,
    );
  }
}

