class DoctorAppointment {
  final String id;
  final String userId;
  final String doctorName;
  final String specialty;
  final DateTime appointmentDate;
  final String location;
  final String? notes;
  final bool reminderSet;
  final DateTime createdAt;
  final DateTime updatedAt;

  DoctorAppointment({
    required this.id,
    required this.userId,
    required this.doctorName,
    required this.specialty,
    required this.appointmentDate,
    required this.location,
    this.notes,
    this.reminderSet = true,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'doctor_name': doctorName,
      'specialty': specialty,
      'appointment_date': appointmentDate.toIso8601String(),
      'location': location,
      'notes': notes,
      'reminder_set': reminderSet,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory DoctorAppointment.fromJson(Map<String, dynamic> json) {
    return DoctorAppointment(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      doctorName: json['doctor_name'] as String,
      specialty: json['specialty'] as String,
      appointmentDate: DateTime.parse(json['appointment_date'] as String),
      location: json['location'] as String,
      notes: json['notes'] as String?,
      reminderSet: json['reminder_set'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  DoctorAppointment copyWith({
    String? id,
    String? userId,
    String? doctorName,
    String? specialty,
    DateTime? appointmentDate,
    String? location,
    String? notes,
    bool? reminderSet,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DoctorAppointment(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      doctorName: doctorName ?? this.doctorName,
      specialty: specialty ?? this.specialty,
      appointmentDate: appointmentDate ?? this.appointmentDate,
      location: location ?? this.location,
      notes: notes ?? this.notes,
      reminderSet: reminderSet ?? this.reminderSet,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
