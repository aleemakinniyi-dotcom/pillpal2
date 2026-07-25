import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/theme/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/doctor_dashboard_screen.dart';
import 'services/auth_service.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'models/medication_log.dart';
import 'models/user_profile.dart';

/// Global navigator key — used by notification tap handlers to navigate
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Global theme mode notifier — read/written from settings screen
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(
  ThemeMode.system,
);

/// Bumped whenever the user's profile changes in a way that affects
/// routing (e.g. switching between doctor and patient mode), so AuthGate
/// refetches the profile instead of serving its cached copy.
final ValueNotifier<int> profileRefreshTick = ValueNotifier(0);

/// Background notification handler — must be top-level, runs in its own isolate.
/// Handles action buttons (Mark as Taken, Snooze) when the app is not in foreground.
@pragma('vm:entry-point')
void onBackgroundNotificationResponse(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Restore saved reminder style so snooze uses correct alarm/notification mode.
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('reminder_style') ?? 'notification';
  NotificationService.instance.reminderStyle = saved == 'alarm'
      ? ReminderStyle.alarm
      : ReminderStyle.notification;
  await _handleNotificationAction(response);
}

/// Shared logic for foreground + background notification responses.
Future<void> _handleNotificationAction(NotificationResponse response) async {
  final payload = response.payload; // medicationId|medicationName|dosage|type

  if (response.actionId == 'mark_taken' && payload != null) {
    final parts = payload.split('|');
    if (parts.length >= 4) {
      final medicationId = parts[0];
      final medicationName = parts[1];
      try {
        // Guard: Supabase.initialize throws if already initialized
        await Supabase.initialize(
          url: 'https://dknbsyrtxixtsmamoubd.supabase.co',
          anonKey: 'sb_publishable_9wZgG3d2d1odYiBIQG9bew_5I1AMyIP',
        );
      } catch (_) {
        // Already initialized — this is expected in the foreground case
      }
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        final now = DateTime.now();
        final log = MedicationLog(
          id: '${medicationId}_${now.millisecondsSinceEpoch}',
          userId: userId,
          medicationId: medicationId,
          medicationName: medicationName,
          scheduledTime: now,
          takenTime: now,
          status: 'taken',
          createdAt: now,
        );
        await DatabaseService.instance.saveMedicationLog(log);
      }
    }
  } else if (response.actionId == 'snooze' && payload != null) {
    // Reschedule the same notification 10 minutes from now
    if (payload.split('|').length >= 4) {
      await NotificationService.instance.snoozeFromPayload(payload);
    }
  }
  // Body tap — navigation is handled in foreground via navigatorKey
}

Future<void> _loadSavedReminderStyle() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('reminder_style') ?? 'notification';
  NotificationService.instance.reminderStyle = saved == 'alarm'
      ? ReminderStyle.alarm
      : ReminderStyle.notification;
}

Future<void> _loadSavedTheme() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('theme_mode') ?? 'system';
  switch (saved) {
    case 'dark':
      themeModeNotifier.value = ThemeMode.dark;
      break;
    case 'light':
      themeModeNotifier.value = ThemeMode.light;
      break;
    default:
      themeModeNotifier.value = ThemeMode.system;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://dknbsyrtxixtsmamoubd.supabase.co',
    anonKey: 'sb_publishable_9wZgG3d2d1odYiBIQG9bew_5I1AMyIP',
  );

  await _loadSavedTheme();
  await _loadSavedReminderStyle();

  // Init notifications once at startup (sets correct device timezone)
  await NotificationService.instance.init(
    onForegroundResponse: (response) async {
      await _handleNotificationAction(response);
      // Body tap — rebuild on AuthGate so role routing and the auth
      // listener stay intact (doctors land on their dashboard, and a
      // later sign-out still works).
      if (response.actionId == null) {
        navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (route) => false,
        );
      }
    },
    onBackgroundResponse: onBackgroundNotificationResponse,
  );
  await NotificationService.instance.requestPermissions();

  runApp(const PillPalApp());
}

class PillPalApp extends StatelessWidget {
  const PillPalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'PillPal',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: const AuthGate(),
        );
      },
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _authService = AuthService();
  // Cache the profile future so it isn't recreated on every rebuild
  Future<UserProfile?>? _profileFuture;
  String? _lastUserId;

  @override
  void initState() {
    super.initState();
    profileRefreshTick.addListener(_invalidateProfileCache);
  }

  @override
  void dispose() {
    profileRefreshTick.removeListener(_invalidateProfileCache);
    super.dispose();
  }

  void _invalidateProfileCache() {
    if (mounted) setState(() => _profileFuture = null);
  }

  Future<UserProfile?> _getProfileFor(String userId) {
    if (_profileFuture == null || _lastUserId != userId) {
      _lastUserId = userId;
      _profileFuture = _fetchProfileWithOfflineFallback(userId);
    }
    return _profileFuture!;
  }

  Future<UserProfile?> _fetchProfileWithOfflineFallback(String userId) async {
    final remote = await _authService.getUserProfile(userId);
    if (remote != null) {
      // Keep the local copy fresh so future offline starts route correctly
      DatabaseService.instance.saveUserProfile(remote).catchError((_) {});
      return remote;
    }
    // Remote null means either no profile OR offline. Fall back to the
    // local copy so a returning user without a connection still lands on
    // their home screen instead of profile setup.
    try {
      return await DatabaseService.instance.getUserProfile(userId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final session = snapshot.data!.session;
          if (session != null) {
            final user = session.user;

            if (user.emailConfirmedAt != null) {
              return FutureBuilder<UserProfile?>(
                future: _getProfileFor(user.id),
                builder: (context, profileSnapshot) {
                  if (profileSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (profileSnapshot.hasData && profileSnapshot.data != null) {
                    // Route by role at the gate — avoids redirect loops in screens
                    final profile = profileSnapshot.data!;
                    return profile.isDoctor
                        ? const DoctorDashboardScreen()
                        : const HomeScreen();
                  } else {
                    return ProfileSetupScreen(
                      userId: user.id,
                      name: user.userMetadata?['name'] ?? '',
                      email: user.email ?? '',
                    );
                  }
                },
              );
            }
          }
        }

        return const LoginScreen();
      },
    );
  }
}
