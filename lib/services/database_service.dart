import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/user_profile.dart';
import '../models/medication.dart';
import '../models/medication_log.dart';
import '../models/doctor_appointment.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('pillpal.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 5,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute('ALTER TABLE user_profile ADD COLUMN avatar_url TEXT');
      } catch (_) {}
    }
    if (oldVersion < 3) {
      // Add role to user_profile (default patient for existing users)
      try {
        await db.execute(
            "ALTER TABLE user_profile ADD COLUMN role TEXT NOT NULL DEFAULT 'patient'");
      } catch (_) {}
      // Add prescribed_by to medications (nullable for self-entered meds)
      try {
        await db.execute(
            'ALTER TABLE medications ADD COLUMN prescribed_by TEXT');
      } catch (_) {}
    }
    if (oldVersion < 4) {
      // Doctor profile fields (specialty, clinic)
      try {
        await db.execute('ALTER TABLE user_profile ADD COLUMN specialty TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE user_profile ADD COLUMN clinic TEXT');
      } catch (_) {}
    }
    if (oldVersion < 5) {
      try {
        await db.execute('ALTER TABLE user_profile ADD COLUMN username TEXT');
      } catch (_) {}
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_profile (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL,
        name TEXT NOT NULL,
        username TEXT,
        role TEXT NOT NULL DEFAULT 'patient',
        age INTEGER,
        medical_conditions TEXT,
        allergies TEXT,
        emergency_contact TEXT,
        emergency_contact_phone TEXT,
        avatar_url TEXT,
        specialty TEXT,
        clinic TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE medications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        type TEXT NOT NULL,
        schedule TEXT NOT NULL,
        reminder_times TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT,
        total_pills INTEGER,
        remaining_pills INTEGER,
        prescription_image_path TEXT,
        notes TEXT,
        status TEXT NOT NULL,
        prescribed_by TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE medication_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        medication_id TEXT NOT NULL,
        medication_name TEXT NOT NULL,
        scheduled_time TEXT NOT NULL,
        taken_time TEXT,
        status TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE doctor_appointments (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        doctor_name TEXT NOT NULL,
        specialty TEXT NOT NULL,
        appointment_date TEXT NOT NULL,
        location TEXT NOT NULL,
        notes TEXT,
        reminder_set INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    final db = await database;
    await db.insert(
      'user_profile',
      profile.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserProfile?> getUserProfile(String userId) async {
    final db = await database;
    final maps = await db.query(
      'user_profile',
      where: 'id = ?',
      whereArgs: [userId],
    );

    if (maps.isEmpty) return null;
    return UserProfile.fromJson(maps.first);
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    final db = await database;
    await db.update(
      'user_profile',
      profile.toJson(),
      where: 'id = ?',
      whereArgs: [profile.id],
    );
  }

  Future<void> saveMedication(Medication medication) async {
    final db = await database;
    final data = medication.toJson();
    data['reminder_times'] = jsonEncode(medication.reminderTimes);
    await db.insert(
      'medications',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Medication>> getMedications(String userId) async {
    final db = await database;
    final maps = await db.query(
      'medications',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );

    return maps.map((map) {
      final data = Map<String, dynamic>.from(map);
      data['reminder_times'] = jsonDecode(map['reminder_times'] as String);
      return Medication.fromJson(data);
    }).toList();
  }

  Future<List<Medication>> getActiveMedications(String userId) async {
    final db = await database;
    final maps = await db.query(
      'medications',
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, 'active'],
      orderBy: 'created_at DESC',
    );

    return maps.map((map) {
      final data = Map<String, dynamic>.from(map);
      data['reminder_times'] = jsonDecode(map['reminder_times'] as String);
      return Medication.fromJson(data);
    }).toList();
  }

  Future<void> updateMedication(Medication medication) async {
    final db = await database;
    final data = medication.toJson();
    data['reminder_times'] = jsonEncode(medication.reminderTimes);
    await db.update(
      'medications',
      data,
      where: 'id = ?',
      whereArgs: [medication.id],
    );
  }

  Future<void> deleteMedication(String medicationId) async {
    final db = await database;
    await db.delete(
      'medications',
      where: 'id = ?',
      whereArgs: [medicationId],
    );
  }

  Future<void> saveMedicationLog(MedicationLog log) async {
    final db = await database;
    await db.insert(
      'medication_logs',
      log.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MedicationLog>> getMedicationLogs(String userId,
      {DateTime? startDate, DateTime? endDate}) async {
    final db = await database;
    String whereClause = 'user_id = ?';
    List<dynamic> whereArgs = [userId];

    if (startDate != null) {
      whereClause += ' AND scheduled_time >= ?';
      whereArgs.add(startDate.toIso8601String());
    }

    if (endDate != null) {
      whereClause += ' AND scheduled_time < ?';
      whereArgs.add(endDate.toIso8601String());
    }

    final maps = await db.query(
      'medication_logs',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'scheduled_time DESC',
    );

    return maps.map((map) => MedicationLog.fromJson(map)).toList();
  }

  Future<void> updateMedicationLog(MedicationLog log) async {
    final db = await database;
    await db.update(
      'medication_logs',
      log.toJson(),
      where: 'id = ?',
      whereArgs: [log.id],
    );
  }

  Future<void> saveDoctorAppointment(DoctorAppointment appointment) async {
    final db = await database;
    final data = appointment.toJson();
    data['reminder_set'] = appointment.reminderSet ? 1 : 0;
    await db.insert(
      'doctor_appointments',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<DoctorAppointment>> getDoctorAppointments(String userId) async {
    final db = await database;
    final maps = await db.query(
      'doctor_appointments',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'appointment_date DESC',
    );

    return maps.map((map) {
      final data = Map<String, dynamic>.from(map);
      data['reminder_set'] = (map['reminder_set'] as int) == 1;
      return DoctorAppointment.fromJson(data);
    }).toList();
  }

  Future<void> updateDoctorAppointment(DoctorAppointment appointment) async {
    final db = await database;
    final data = appointment.toJson();
    data['reminder_set'] = appointment.reminderSet ? 1 : 0;
    await db.update(
      'doctor_appointments',
      data,
      where: 'id = ?',
      whereArgs: [appointment.id],
    );
  }

  Future<void> deleteDoctorAppointment(String appointmentId) async {
    final db = await database;
    await db.delete(
      'doctor_appointments',
      where: 'id = ?',
      whereArgs: [appointmentId],
    );
  }

  Future<String> exportData(String userId) async {
    final profile = await getUserProfile(userId);
    final medications = await getMedications(userId);
    final logs = await getMedicationLogs(userId);
    final appointments = await getDoctorAppointments(userId);

    final exportData = {
      'version': '1.0',
      'exported_at': DateTime.now().toIso8601String(),
      'user_profile': profile?.toJson(),
      'medications': medications.map((m) => m.toJson()).toList(),
      'medication_logs': logs.map((l) => l.toJson()).toList(),
      'doctor_appointments': appointments.map((a) => a.toJson()).toList(),
    };

    return jsonEncode(exportData);
  }

  Future<void> importData(String jsonData) async {
    final data = jsonDecode(jsonData);

    if (data['user_profile'] != null) {
      final profile = UserProfile.fromJson(data['user_profile']);
      await saveUserProfile(profile);
    }

    if (data['medications'] != null) {
      for (var medData in data['medications']) {
        final medication = Medication.fromJson(medData);
        await saveMedication(medication);
      }
    }

    if (data['medication_logs'] != null) {
      for (var logData in data['medication_logs']) {
        final log = MedicationLog.fromJson(logData);
        await saveMedicationLog(log);
      }
    }

    if (data['doctor_appointments'] != null) {
      for (var appointmentData in data['doctor_appointments']) {
        final appointment = DoctorAppointment.fromJson(appointmentData);
        await saveDoctorAppointment(appointment);
      }
    }
  }

  /// Deletes only the given user's rows. Several people may share a device,
  /// so an unscoped delete here would silently destroy another account's
  /// medications, logs and appointments.
  Future<void> clearAllData(String userId) async {
    final db = await database;
    await db.delete('user_profile', where: 'id = ?', whereArgs: [userId]);
    await db.delete('medications', where: 'user_id = ?', whereArgs: [userId]);
    await db
        .delete('medication_logs', where: 'user_id = ?', whereArgs: [userId]);
    await db.delete('doctor_appointments',
        where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}
