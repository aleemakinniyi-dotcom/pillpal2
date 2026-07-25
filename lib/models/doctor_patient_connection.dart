class DoctorPatientConnection {
  final String id;
  final String doctorId;
  final String patientId;
  final String status; // 'pending' | 'active' | 'removed' | 'declined' | 'removed_by_doctor'
  final String? doctorNotes;
  final String initiatedBy; // 'patient' | 'doctor'
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined fields — populated when fetching with profile data
  final String? doctorName;
  final String? doctorSpecialty;
  final String? patientName;
  final String? patientEmail;
  final String? patientUsername;

  const DoctorPatientConnection({
    required this.id,
    required this.doctorId,
    required this.patientId,
    required this.status,
    this.doctorNotes,
    this.initiatedBy = 'patient',
    required this.createdAt,
    required this.updatedAt,
    this.doctorName,
    this.doctorSpecialty,
    this.patientName,
    this.patientEmail,
    this.patientUsername,
  });

  factory DoctorPatientConnection.fromJson(Map<String, dynamic> json) {
    final doctorProfile = json['doctor'] as Map<String, dynamic>?;
    final patientProfile = json['patient'] as Map<String, dynamic>?;
    return DoctorPatientConnection(
      id: json['id'] as String,
      doctorId: json['doctor_id'] as String,
      patientId: json['patient_id'] as String,
      status: json['status'] as String,
      doctorNotes: json['doctor_notes'] as String?,
      initiatedBy: json['initiated_by'] as String? ?? 'patient',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      doctorName: doctorProfile?['name'] as String?,
      doctorSpecialty: doctorProfile?['specialty'] as String?,
      patientName: patientProfile?['name'] as String?,
      patientEmail: patientProfile?['email'] as String?,
      patientUsername: patientProfile?['username'] as String?,
    );
  }

  DoctorPatientConnection copyWith({String? status}) {
    return DoctorPatientConnection(
      id: id,
      doctorId: doctorId,
      patientId: patientId,
      status: status ?? this.status,
      doctorNotes: doctorNotes,
      initiatedBy: initiatedBy,
      createdAt: createdAt,
      updatedAt: updatedAt,
      doctorName: doctorName,
      doctorSpecialty: doctorSpecialty,
      patientName: patientName,
      patientEmail: patientEmail,
      patientUsername: patientUsername,
    );
  }
}
