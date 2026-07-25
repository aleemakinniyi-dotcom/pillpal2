class DoctorNotification {
  final String id;
  final String doctorId;
  final String patientId;
  final String type; // 'low_stock' | 'missed_doses'
  final String? medicationId;
  final String message;
  final bool read;
  final DateTime createdAt;

  // Joined
  final String? patientName;

  const DoctorNotification({
    required this.id,
    required this.doctorId,
    required this.patientId,
    required this.type,
    this.medicationId,
    required this.message,
    required this.read,
    required this.createdAt,
    this.patientName,
  });

  factory DoctorNotification.fromJson(Map<String, dynamic> json) {
    final patientProfile = json['patient'] as Map<String, dynamic>?;
    return DoctorNotification(
      id: json['id'] as String,
      doctorId: json['doctor_id'] as String,
      patientId: json['patient_id'] as String,
      type: json['type'] as String,
      medicationId: json['medication_id'] as String?,
      message: json['message'] as String,
      read: json['read'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      patientName: patientProfile?['name'] as String?,
    );
  }

  DoctorNotification copyWith({bool? read}) {
    return DoctorNotification(
      id: id,
      doctorId: doctorId,
      patientId: patientId,
      type: type,
      medicationId: medicationId,
      message: message,
      read: read ?? this.read,
      createdAt: createdAt,
      patientName: patientName,
    );
  }
}
