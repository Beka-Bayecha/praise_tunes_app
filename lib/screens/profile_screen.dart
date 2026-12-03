import 'dart:async';

import 'package:material_ui/material_ui.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import '../app/localized_text.dart';
import '../app/theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _nameKey = 'praisetunes_profile_name';
  static const _emailKey = 'praisetunes_profile_email';
  static const _activeKey = 'praisetunes_profile_active';

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocalProfileActive = false;
  bool get _hasProfile => _nameController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      _nameController.text = preferences.getString(_nameKey) ?? '';
      _emailController.text = preferences.getString(_emailKey) ?? '';
      _isLocalProfileActive =
          _nameController.text.trim().isNotEmpty &&
          (preferences.getBool(_activeKey) ?? true);
    } catch (error) {
      if (mounted) _showMessage('Could not load profile: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      final nameSaved = await preferences.setString(
        _nameKey,
        _nameController.text.trim(),
      );
      final email = _emailController.text.trim();
      final emailSaved = email.isEmpty
          ? await preferences.remove(_emailKey)
          : await preferences.setString(_emailKey, email);
      final activeSaved = await preferences.setBool(_activeKey, true);
      if (!nameSaved || !emailSaved || !activeSaved) {
        throw StateError('Profile information could not be saved.');
      }
      _isLocalProfileActive = true;
      if (mounted) _showMessage(context.tr('Profile information saved.'));
    } catch (error) {
      if (mounted) _showMessage('Could not save profile: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _isLocalProfileActive = _hasProfile && _isLocalProfileActive;
        });
      }
    }
  }

  Future<void> _toggleLocalProfileSession() async {
    if (!_hasProfile) {
      _showMessage(
        context.tr(
          'No profile is saved on this device. Create a profile first.',
        ),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      final isActive = !_isLocalProfileActive;
      if (!await preferences.setBool(_activeKey, isActive)) {
        throw StateError('Profile session could not be updated.');
      }
      if (!mounted) return;
      setState(() => _isLocalProfileActive = isActive);
      _showMessage(
        context.tr(
          isActive
              ? 'Signed in on this device.'
              : 'Signed out from this device.',
        ),
      );
    } catch (error) {
      if (mounted) _showMessage('Could not update profile session: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _removeLocalProfile() async {
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Remove profile?')),
        content: Text(
          context.tr('This permanently deletes this profile from this device.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('Remove')),
          ),
        ],
      ),
    );
    if (shouldRemove != true || !mounted) return;
    setState(() => _isSaving = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      final nameRemoved =
          !preferences.containsKey(_nameKey) ||
          await preferences.remove(_nameKey);
      final emailRemoved =
          !preferences.containsKey(_emailKey) ||
          await preferences.remove(_emailKey);
      final activeRemoved =
          !preferences.containsKey(_activeKey) ||
          await preferences.remove(_activeKey);
      if (!nameRemoved || !emailRemoved || !activeRemoved) {
        throw StateError('Profile information could not be removed.');
      }
      if (!mounted) return;
      _nameController.clear();
      _emailController.clear();
      setState(() => _isLocalProfileActive = false);
      _showMessage(context.tr('Local profile removed.'));
    } catch (error) {
      if (mounted) _showMessage('Could not remove profile: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sign in or create account')),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
                children: [
                  Center(
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.primary,
                            AppTheme.primary.withValues(alpha: 0.35),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primary.withValues(alpha: 0.25),
                            blurRadius: 28,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        size: 44,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Sign in or create account',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'This profile is saved on this device only. Signing in here does not verify an online account.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: context.tr('Display name'),
                      hintText: context.tr('Your name'),
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? context.tr('Your name')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: context.tr('Email address (optional)'),
                      hintText: context.tr('Email address (optional)'),
                      prefixIcon: const Icon(Icons.alternate_email_rounded),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _saveProfile,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _hasProfile ? 'Save profile' : 'Create account',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: AppTheme.primary,
                      foregroundColor: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _toggleLocalProfileSession,
                    icon: Icon(
                      _hasProfile && _isLocalProfileActive
                          ? Icons.logout_rounded
                          : Icons.login_rounded,
                    ),
                    label: Text(
                      _hasProfile && _isLocalProfileActive
                          ? 'Log out'
                          : _hasProfile
                          ? 'Sign in on this device'
                          : 'Sign in',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: AppTheme.textSecondary,
                    ),
                  ),
                  if (_hasProfile) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _isSaving ? null : _removeLocalProfile,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Remove local profile'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
  );
}
