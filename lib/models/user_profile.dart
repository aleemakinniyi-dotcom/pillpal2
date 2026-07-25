class UserProfile {
  final String id;
  final String email;
  final String name;
  final String? username; // unique handle; generated server-side if absent
  final String role; // 'patient' | 'doctor'
  final int? age;
  final String? medicalConditions;
  final String? allergies;
  final String? emergencyContact;
  final String? emergencyContactPhone;
  final String? avatarUrl;
  final String? specialty; // doctors only
  final String? clinic; // doctors only
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isDoctor => role == 'doctor';

  UserProfile({
    required this.id,
    required this.email,
    required this.name,
    this.username,
    this.role = 'patient',
    this.age,
    this.medicalConditions,
    this.allergies,
    this.emergencyContact,
    this.emergencyContactPhone,
    this.avatarUrl,
    this.specialty,
    this.clinic,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'username': username,
      'role': role,
      'age': age,
      'medical_conditions': medicalConditions,
      'allergies': allergies,
      'emergency_contact': emergencyContact,
      'emergency_contact_phone': emergencyContactPhone,
      'avatar_url': avatarUrl,
      'specialty': specialty,
      'clinic': clinic,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
      username: json['username'] as String?,
      role: json['role'] as String? ?? 'patient',
      age: json['age'] as int?,
      medicalConditions: json['medical_conditions'] as String?,
      allergies: json['allergies'] as String?,
      emergencyContact: json['emergency_contact'] as String?,
      emergencyContactPhone: json['emergency_contact_phone'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      specialty: json['specialty'] as String?,
      clinic: json['clinic'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? name,
    String? username,
    String? role,
    int? age,
    String? medicalConditions,
    String? allergies,
    String? emergencyContact,
    String? emergencyContactPhone,
    String? avatarUrl,
    String? specialty,
    String? clinic,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      username: username ?? this.username,
      role: role ?? this.role,
      age: age ?? this.age,
      medicalConditions: medicalConditions ?? this.medicalConditions,
      allergies: allergies ?? this.allergies,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      emergencyContactPhone: emergencyContactPhone ?? this.emergencyContactPhone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      specialty: specialty ?? this.specialty,
      clinic: clinic ?? this.clinic,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
