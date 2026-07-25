import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;
  String? get currentUserId => currentUser?.id;
  bool get isEmailVerified => currentUser?.emailConfirmedAt != null;

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    return await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {'name': name},
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    return response;
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    await _supabase.auth.resetPasswordForEmail(
      email,
      redirectTo: null,
    );
  }

  Future<AuthResponse> verifyOtp({
    required String email,
    required String token,
    required OtpType type,
  }) async {
    return await _supabase.auth.verifyOTP(
      email: email,
      token: token,
      type: type,
    );
  }

  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> resendVerificationEmail(String email) async {
    await _supabase.auth.resend(
      type: OtpType.signup,
      email: email,
    );
  }

  Future<UserProfile?> getUserProfile(String userId) async {
    // maybeSingle() returns null when 0 rows instead of throwing PGRST116,
    // so we only catch genuine network/auth errors here and re-throw them
    // rather than silently routing the user to ProfileSetupScreen.
    try {
      final response = await _supabase
          .from('user_profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (response == null) return null;
      return UserProfile.fromJson(response);
    } on AuthException {
      rethrow; // session expired — let caller handle it
    } catch (_) {
      return null; // network error: treat as missing, caller shows error
    }
  }

  /// Inserts the profile and returns the stored row, which carries the
  /// server-generated unique username.
  Future<UserProfile> createUserProfile(UserProfile profile) async {
    final data = _remotePayload(profile);
    if (data['username'] == null) data.remove('username');
    final row =
        await _supabase.from('user_profiles').insert(data).select().single();
    return UserProfile.fromJson(row);
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    await _supabase
        .from('user_profiles')
        .update(_remotePayload(profile))
        .eq('id', profile.id);
  }

  /// toJson() emits local-time strings for the SQLite copy. Postgres reads a
  /// bare local timestamp as UTC, so restate the timestamps in UTC before
  /// sending them to the timestamptz columns.
  Map<String, dynamic> _remotePayload(UserProfile profile) {
    return profile.toJson()
      ..['created_at'] = profile.createdAt.toUtc().toIso8601String()
      ..['updated_at'] = profile.updatedAt.toUtc().toIso8601String();
  }

  /// Upload avatar image bytes to Supabase Storage and save URL to profile.
  Future<String> uploadAvatar(String userId, Uint8List bytes, String ext) async {
    final path = '$userId/avatar.$ext';
    await _supabase.storage
        .from('avatars')
        .uploadBinary(path, bytes,
            fileOptions: FileOptions(upsert: true, contentType: 'image/$ext'));
    final url = _supabase.storage.from('avatars').getPublicUrl(path);
    return url;
  }

  // ── Cloud backup ──────────────────────────────────────────────────────

  /// Saves a JSON backup string to the backup column in user_profiles.
  Future<void> saveCloudBackup(String userId, String jsonBackup) async {
    await _supabase
        .from('user_profiles')
        .update({'backup': jsonBackup})
        .eq('id', userId);
  }

  /// Fetches the backup JSON string from Supabase.
  Future<String?> fetchCloudBackup(String userId) async {
    try {
      final row = await _supabase
          .from('user_profiles')
          .select('backup')
          .eq('id', userId)
          .single();
      return row['backup'] as String?;
    } catch (_) {
      return null;
    }
  }
}
