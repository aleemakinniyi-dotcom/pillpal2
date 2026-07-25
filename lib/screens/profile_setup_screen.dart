import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/user_profile.dart';
import '../main.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String userId;
  final String name;
  final String email;

  const ProfileSetupScreen({
    super.key,
    required this.userId,
    required this.name,
    required this.email,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageController = TextEditingController();
  final _medicalConditionsController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _emergencyContactController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _clinicController = TextEditingController();
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;
  bool _isLoading = false;
  String _role = 'patient';

  @override
  void dispose() {
    _ageController.dispose();
    _medicalConditionsController.dispose();
    _allergiesController.dispose();
    _emergencyContactController.dispose();
    _emergencyPhoneController.dispose();
    _specialtyController.dispose();
    _clinicController.dispose();
    super.dispose();
  }

  Future<void> _handleSkip() async {
    // Save a minimal profile so AuthGate can route correctly on every
    // subsequent cold start. Without this, missing Supabase row sends
    // the user back to ProfileSetupScreen indefinitely.
    setState(() => _isLoading = true);
    try {
      final now = DateTime.now();
      final minimal = UserProfile(
        id: widget.userId,
        email: widget.email,
        name: widget.name.isNotEmpty ? widget.name : widget.email.split('@').first,
        role: _role,
        createdAt: now,
        updatedAt: now,
      );
      await _authService.createUserProfile(minimal);
      await _dbService.saveUserProfile(minimal);
    } catch (_) {
      // Best-effort — if save fails the user can still continue and
      // will be prompted again on next cold start, which is acceptable.
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
    if (mounted) {
      profileRefreshTick.value++;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
    }
  }

  Future<void> _handleSaveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final profile = UserProfile(
        id: widget.userId,
        email: widget.email,
        name: widget.name,
        role: _role,
        age: _ageController.text.isNotEmpty
            ? int.tryParse(_ageController.text)
            : null,
        medicalConditions: _medicalConditionsController.text.isNotEmpty
            ? _medicalConditionsController.text.trim()
            : null,
        allergies: _allergiesController.text.isNotEmpty
            ? _allergiesController.text.trim()
            : null,
        emergencyContact: _emergencyContactController.text.isNotEmpty
            ? _emergencyContactController.text.trim()
            : null,
        emergencyContactPhone: _emergencyPhoneController.text.isNotEmpty
            ? _emergencyPhoneController.text.trim()
            : null,
        specialty: _role == 'doctor' && _specialtyController.text.isNotEmpty
            ? _specialtyController.text.trim()
            : null,
        clinic: _role == 'doctor' && _clinicController.text.isNotEmpty
            ? _clinicController.text.trim()
            : null,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save to Supabase AND local DB
      await _authService.createUserProfile(profile);
      await _dbService.saveUserProfile(profile);

      if (mounted) {
        // Fresh AuthGate: routes doctors to their dashboard, patients to
        // home, and keeps the auth listener alive for later sign-out.
        profileRefreshTick.value++;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHelper.friendly(e)),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complete Your Profile')),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryBlue.withValues(alpha: 0.05),
              AppTheme.secondaryMint.withValues(alpha: 0.05),
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Role picker
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('I am a...',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _RoleOption(
                                  label: 'Patient',
                                  icon: Icons.person_outline,
                                  selected: _role == 'patient',
                                  onTap: () => setState(() => _role = 'patient'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _RoleOption(
                                  label: 'Doctor',
                                  icon: Icons.medical_services_outlined,
                                  selected: _role == 'doctor',
                                  onTap: () => setState(() => _role = 'doctor'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_role == 'doctor') ...[
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Practice Details',
                                style:
                                    Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              'Shown to patients when they search for you.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _specialtyController,
                              decoration: const InputDecoration(
                                labelText: 'Specialty (Optional)',
                                prefixIcon:
                                    Icon(Icons.medical_information_outlined),
                                hintText: 'e.g. Cardiology, General Practice',
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _clinicController,
                              decoration: const InputDecoration(
                                labelText: 'Clinic / Hospital (Optional)',
                                prefixIcon:
                                    Icon(Icons.local_hospital_outlined),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    'Personalise your experience',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppTheme.primaryBlue,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All fields are optional and can be updated later',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: AppTheme.subtleGrey),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Personal Information',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _ageController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Age (Optional)',
                              prefixIcon: Icon(Icons.cake_outlined),
                            ),
                            validator: (value) {
                              if (value != null && value.isNotEmpty) {
                                final age = int.tryParse(value);
                                if (age == null || age < 1 || age > 150) {
                                  return 'Please enter a valid age';
                                }
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _medicalConditionsController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Medical Conditions (Optional)',
                              prefixIcon:
                                  Icon(Icons.health_and_safety_outlined),
                              hintText: 'e.g. Diabetes, Hypertension',
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _allergiesController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Allergies (Optional)',
                              prefixIcon:
                                  Icon(Icons.warning_amber_outlined),
                              hintText: 'e.g. Penicillin, Peanuts',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Emergency Contact',
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _emergencyContactController,
                            decoration: const InputDecoration(
                              labelText: 'Contact Name (Optional)',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _emergencyPhoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Contact Phone (Optional)',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          _isLoading ? null : _handleSaveProfile,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(
                                          Colors.white)),
                            )
                          : const Text('Complete Setup'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _isLoading ? null : _handleSkip,
                    child: const Text('Skip for now'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.primaryBlue : AppTheme.subtleGrey;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? AppTheme.primaryBlue : AppTheme.subtleGrey.withValues(alpha: 0.4),
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
          color: selected
              ? AppTheme.primaryBlue.withValues(alpha: 0.07)
              : Colors.transparent,
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
