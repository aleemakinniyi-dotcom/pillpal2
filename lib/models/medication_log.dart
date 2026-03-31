class MedicationLog {
  final String id;
  final String userId;
  final String medicationId;
  final String medicationName;
  final DateTime scheduledTime;
  final DateTime? takenTime;
  final String status;
  final String? notes;
  final DateTime createdAt;

  MedicationLog({
    required this.id,
    required this.userId,
    required this.medicationId,
    required this.medicationName,
    required this.scheduledTime,
    this.takenTime,
    required this.status,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'medication_id': medicationId,
      'medication_name': medicationName,
      'scheduled_time': scheduledTime.toIso8601String(),
      'taken_time': takenTime?.toIso8601String(),
      'status': status,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory MedicationLog.fromJson(Map<String, dynamic> json) {
    return MedicationLog(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      medicationId: json['medication_id'] as String,
      medicationName: json['medication_name'] as String,
      scheduledTime: DateTime.parse(json['scheduled_time'] as String),
      takenTime: json['taken_time'] != null ? DateTime.parse(json['taken_time'] as String) : null,
      status: json['status'] as String,
      notes: json['notes'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  // Pass clearTakenTime: true to explicitly set takenTime to null
  MedicationLog copyWith({
    String? id,
    String? userId,
    String? medicationId,
    String? medicationName,
    DateTime? scheduledTime,
    DateTime? takenTime,
    bool clearTakenTime = false,
    String? status,
    String? notes,
    DateTime? createdAt,
  }) {
    return MedicationLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      medicationId: medicationId ?? this.medicationId,
      medicationName: medicationName ?? this.medicationName,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      takenTime: clearTakenTime ? null : (takenTime ?? this.takenTime),
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
