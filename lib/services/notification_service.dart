import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import '../models/medication.dart';

/// Reminder style chosen by the user.
enum ReminderStyle { notification, alarm }

class NotificationService {
  static final NotificationService instance = NotificationService._init();
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// Controls whether medication reminders fire as a full-screen alarm
  /// or as a standard high-priority notification.
  ReminderStyle reminderStyle = ReminderStyle.notification;

  /// Whether the timezone has been initialized in this isolate.
  bool _tzInitialized = false;

  NotificationService._init();

  /// iOS requires action buttons to be registered as categories at init
  /// time (unlike Android, where they are declared per-notification).
  /// Both medication notification styles reference this category.
  static const String _iosMedicationCategoryId = 'medication_actions';

  static final List<DarwinNotificationCategory> _iosCategories = [
    DarwinNotificationCategory(
      _iosMedicationCategoryId,
      actions: [
        DarwinNotificationAction.plain(
          'mark_taken',
          'Mark as Taken',
          options: {DarwinNotificationActionOption.foreground},
        ),
        DarwinNotificationAction.plain('snooze', 'Snooze 10 min'),
      ],
    ),
  ];

  // ── Timezone helper ──────────────────────────────────────────────────────

  /// Ensures timezone data is initialized before any tz.local access.
  /// Safe to call multiple times — no-ops after first call.
  Future<void> _ensureTimezone() async {
    if (_tzInitialized) return;
    tz.initializeTimeZones();
    try {
      final TimezoneInfo info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Fall back to UTC if we can't get the local timezone
      tz.setLocalLocation(tz.UTC);
    }
    _tzInitialized = true;
  }

  // ── Init ────────────────────────────────────────────────────────────────

  Future<void> init({
    void Function(NotificationResponse)? onForegroundResponse,
    void Function(NotificationResponse)? onBackgroundResponse,
  }) async {
    await _ensureTimezone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    final iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: _iosCategories,
    );

    await _notifications.initialize(
      settings: InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse:
          onForegroundResponse ?? _defaultForegroundHandler,
      onDidReceiveBackgroundNotificationResponse:
          onBackgroundResponse ?? _defaultBackgroundHandler,
    );
  }

  static void _defaultForegroundHandler(NotificationResponse r) {}

  @pragma('vm:entry-point')
  static void _defaultBackgroundHandler(NotificationResponse r) {}

  // ── Permissions ─────────────────────────────────────────────────────────

  Future<void> requestPermissions() async {
    final androidImpl = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    // POST_NOTIFICATIONS (Android 13+)
    await androidImpl?.requestNotificationsPermission();

    // SCHEDULE_EXACT_ALARM — required for alarmClock mode on Android 12+
    // This opens the system "Alarms & Reminders" settings page if not granted.
    await androidImpl?.requestExactAlarmsPermission();

    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Android 14+ revokes USE_FULL_SCREEN_INTENT by default; without the
  /// runtime grant, alarm-style reminders fire as ordinary notifications
  /// instead of waking the screen. Opens the system grant page if needed.
  /// No-op on iOS and on Android versions where the grant is automatic.
  Future<void> requestFullScreenIntentPermission() async {
    try {
      await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestFullScreenIntentPermission();
    } catch (_) {
      // Older plugin/OS combinations may not support this call.
    }
  }

  // ── Notification details factories ───────────────────────────────────────

  /// Standard high-priority notification with action buttons.
  NotificationDetails _medicationNotificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        'medication_reminders_v2',
        'Medication Reminders',
        channelDescription: 'Reminders to take your medications on time',
        importance: Importance.max,
        priority: Priority.high,
        ticker: 'Medication Reminder',
        playSound: true,
        enableVibration: true,
        actions: [
          AndroidNotificationAction(
            'mark_taken',
            'Mark as Taken',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'snooze',
            'Snooze 10 min',
            cancelNotification: true,
          ),
        ],
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        categoryIdentifier: _iosMedicationCategoryId,
      ),
    );
  }

  /// Full-screen alarm-style notification.
  /// Channel ID is versioned (v2) so Android creates it fresh with correct
  /// audioAttributesUsage=alarm — old cached channels are bypassed.
  NotificationDetails _medicationAlarmDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'medication_alarms_v2',
        'Medication Alarms',
        channelDescription: 'Full-screen alarm reminders for medications',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        ticker: 'Medication Alarm',
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 500, 200, 500, 200, 500]),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        actions: const [
          AndroidNotificationAction(
            'mark_taken',
            'Take Now',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'snooze',
            'Snooze 10 min',
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
        categoryIdentifier: _iosMedicationCategoryId,
      ),
    );
  }

  // ── Medication reminders ─────────────────────────────────────────────────

  /// Schedules a daily recurring notification/alarm for every reminder time.
  /// Payload format: "medicationId|medicationName|dosage|type"
  Future<void> scheduleMedicationReminders(Medication medication) async {
    await _ensureTimezone();
    await cancelMedicationReminders(medication.id);

    final isAlarm = reminderStyle == ReminderStyle.alarm;
    final payload =
        '${medication.id}|${medication.name}|${medication.dosage}|${medication.type}';
    final details = isAlarm
        ? _medicationAlarmDetails()
        : _medicationNotificationDetails();
    final scheduleMode = isAlarm
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.exactAllowWhileIdle;
    final title = isAlarm
        ? '⏰ Time to take ${medication.name}!'
        : '💊 Time to take ${medication.name}';

    final body = '${medication.dosage} · ${medication.type}';

    for (int i = 0; i < medication.reminderTimes.length; i++) {
      final parts = medication.reminderTimes[i].split(':');
      if (parts.length < 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      if (medication.schedule == 'Weekly') {
        // Repeat on the weekday the medication was started.
        while (scheduled.weekday != medication.startDate.weekday) {
          scheduled = scheduled.add(const Duration(days: 1));
        }
        await _notifications.zonedSchedule(
          id: _medId(medication.id, i),
          title: title,
          body: body,
          payload: payload,
          scheduledDate: scheduled,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      } else if (medication.schedule == 'Every other day') {
        // No native every-other-day repeat exists, so schedule the next
        // 15 occurrences (30 days) as one-shots. They are refreshed every
        // time this method runs (app open, medication edit, style change).
        final startDay = DateTime(
          medication.startDate.year,
          medication.startDate.month,
          medication.startDate.day,
        );
        final daysSinceStart = DateTime(
          scheduled.year,
          scheduled.month,
          scheduled.day,
        ).difference(startDay).inDays;
        if (daysSinceStart % 2 != 0) {
          scheduled = scheduled.add(const Duration(days: 1));
        }
        for (int k = 0; k < 15; k++) {
          final occurrence = scheduled.add(Duration(days: 2 * k));
          await _notifications.zonedSchedule(
            // Slots 24+ namespace the one-shots away from repeating ids
            id: _medId(medication.id, 24 + i * 16 + k),
            title: title,
            body: body,
            payload: payload,
            scheduledDate: occurrence,
            notificationDetails: details,
            androidScheduleMode: scheduleMode,
          );
        }
      } else {
        // 'Daily' and 'Custom': repeat every day at this time.
        await _notifications.zonedSchedule(
          id: _medId(medication.id, i),
          title: title,
          body: body,
          payload: payload,
          scheduledDate: scheduled,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    }
  }

  Future<void> cancelMedicationReminders(
    String medicationId, {
    // Covers repeating slots (0-23) and every-other-day one-shots
    // (24 + timeIndex * 16 + occurrence). 200 leaves room for 11 reminder
    // times; below that, stale one-shots would survive a cancel.
    int maxSlots = 200,
  }) async {
    for (int i = 0; i < maxSlots; i++) {
      await _notifications.cancel(id: _medId(medicationId, i));
    }
  }

  // ── Snooze ───────────────────────────────────────────────────────────────

  /// Reschedules a medication notification 10 minutes from now.
  /// Safe to call from the background isolate — initializes timezone itself.
  Future<void> snoozeFromPayload(String payload) async {
    await _ensureTimezone();

    final parts = payload.split('|');
    if (parts.length < 4) return;

    // Also ensure the plugin is initialized in this isolate (both platforms;
    // this runs in the background isolate where init() never ran)
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    final iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: _iosCategories,
    );
    await _notifications.initialize(
      settings: InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    final isAlarm = reminderStyle == ReminderStyle.alarm;
    final snoozedAt = tz.TZDateTime.now(
      tz.local,
    ).add(const Duration(minutes: 10));
    final details = isAlarm
        ? _medicationAlarmDetails()
        : _medicationNotificationDetails();

    await _notifications.zonedSchedule(
      id: (payload.hashCode ^ DateTime.now().millisecondsSinceEpoch).remainder(
        0x7FFFFFFF,
      ),
      title: '⏰ Snoozed: ${parts[1]}',
      body: '${parts[2]} · ${parts[3]}',
      payload: payload,
      scheduledDate: snoozedAt,
      notificationDetails: details,
      androidScheduleMode: isAlarm
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  // ── Appointment reminders ─────────────────────────────────────────────────

  /// Schedules one-shot reminders: 24 h before and 1 h before.
  Future<void> scheduleAppointmentReminder(
    String id,
    String doctorName,
    DateTime appointmentDate,
  ) async {
    await _ensureTimezone();
    await cancelAppointmentReminder(id);

    final hour = appointmentDate.hour;
    final minute = appointmentDate.minute;
    final period = hour < 12 ? 'AM' : 'PM';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final timeStr = '$displayHour:${minute.toString().padLeft(2, '0')} $period';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'appointment_reminders_v2',
        'Appointment Reminders',
        channelDescription: 'Notifications for upcoming doctor appointments',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    final oneDayBefore = appointmentDate.subtract(const Duration(days: 1));
    if (oneDayBefore.isAfter(DateTime.now())) {
      await _notifications.zonedSchedule(
        id: id.hashCode,
        title: '📅 Appointment Tomorrow',
        body: 'Dr. $doctorName at $timeStr',
        payload: 'appointment|$id',
        scheduledDate: tz.TZDateTime.from(oneDayBefore, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }

    final oneHourBefore = appointmentDate.subtract(const Duration(hours: 1));
    if (oneHourBefore.isAfter(DateTime.now())) {
      await _notifications.zonedSchedule(
        id: '${id}_1h'.hashCode,
        title: '⏰ Appointment in 1 Hour',
        body: 'Dr. $doctorName at $timeStr. See you soon!',
        payload: 'appointment|$id',
        scheduledDate: tz.TZDateTime.from(oneHourBefore, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelAppointmentReminder(String id) async {
    await _notifications.cancel(id: id.hashCode);
    await _notifications.cancel(id: '${id}_1h'.hashCode);
  }

  // ── Instant ──────────────────────────────────────────────────────────────

  Future<void> showInstantNotification(String title, String body) async {
    await _notifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'instant_notifications',
          'Instant Notifications',
          channelDescription: 'Immediate in-app notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  int _medId(String medicationId, int slot) => '${medicationId}_$slot'.hashCode;
}
