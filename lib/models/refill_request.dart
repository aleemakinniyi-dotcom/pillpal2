class RefillRequest {
  final String id;
  final String patientId;
  final String doctorId;
  final String medicationId;
  final String medicationName;
  final String status; // 'pending' | 'approved' | 'denied'
  final bool acknowledged;
  final DateTime createdAt;

  // Joined
  final String? patientName;
  final String? doctorName;

  const RefillRequest({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.medicationId,
    required this.medicationName,
    required this.status,
    required this.acknowledged,
    required this.createdAt,
    this.patientName,
    this.doctorName,
  });

  factory RefillRequest.fromJson(Map<String, dynamic> json) {
    final patient = json['patient'] as Map<String, dynamic>?;
    final doctor = json['doctor'] as Map<String, dynamic>?;
    return RefillRequest(
      id: json['id'] as String,
      patientId: json['patient_id'] as String,
      doctorId: json['doctor_id'] as String,
      medicationId: json['medication_id'] as String,
      medicationName: json['medication_name'] as String,
      status: json['status'] as String,
      acknowledged: json['acknowledged'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      patientName: patient?['name'] as String?,
      doctorName: doctor?['name'] as String?,
    );
  }
}
