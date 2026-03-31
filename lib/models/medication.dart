class Medication {
  final String id;
  final String userId;
  final String name;
  final String dosage;
  final String type;
  final String schedule;
  final List<String> reminderTimes;
  final DateTime startDate;
  final DateTime? endDate;
  final int? totalPills;
  final int? remainingPills;
  final String? prescriptionImagePath;
  final String? notes;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Medication({
    required this.id,
    required this.userId,
    required this.name,
    required this.dosage,
    required this.type,
    required this.schedule,
    required this.reminderTimes,
    required this.startDate,
    this.endDate,
    this.totalPills,
    this.remainingPills,
    this.prescriptionImagePath,
    this.notes,
    this.status = 'active',
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'dosage': dosage,
      'type': type,
      'schedule': schedule,
      'reminder_times': reminderTimes,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate?.toIso8601String(),
      'total_pills': totalPills,
      'remaining_pills': remainingPills,
      'prescription_image_path': prescriptionImagePath,
      'notes': notes,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Medication.fromJson(Map<String, dynamic> json) {
    return Medication(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      dosage: json['dosage'] as String,
      type: json['type'] as String,
      schedule: json['schedule'] as String,
      reminderTimes: (json['reminder_times'] as List<dynamic>).cast<String>(),
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: json['end_date'] != null ? DateTime.parse(json['end_date'] as String) : null,
      totalPills: json['total_pills'] as int?,
      remainingPills: json['remaining_pills'] as int?,
      prescriptionImagePath: json['prescription_image_path'] as String?,
      notes: json['notes'] as String?,
      status: json['status'] as String? ?? 'active',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Medication copyWith({
    String? id,
    String? userId,
    String? name,
    String? dosage,
    String? type,
    String? schedule,
    List<String>? reminderTimes,
    DateTime? startDate,
    DateTime? endDate,
    int? totalPills,
    int? remainingPills,
    String? prescriptionImagePath,
    String? notes,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Medication(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      type: type ?? this.type,
      schedule: schedule ?? this.schedule,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      totalPills: totalPills ?? this.totalPills,
      remainingPills: remainingPills ?? this.remainingPills,
      prescriptionImagePath: prescriptionImagePath ?? this.prescriptionImagePath,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
