import 'package:firebase_auth/firebase_auth.dart';
import '../services/visits.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/screens/auth_screen.dart';
import 'package:connect_well_nepal/screens/admin_verification_screen.dart';
import 'package:connect_well_nepal/utils/colors.dart';

/// SettingsScreen - App settings and preferences
///
/// Features:
/// - Dark mode toggle
/// - Notifications toggle
/// - Language selection
/// - Account settings
/// - Logout option
/// - About section
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<bool> admin = () {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Future.value(false);
    return user.getIdTokenResult().then((token) => token.claims?['admin'] == true);
  }();
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Consumer<AppProvider>(
        builder: (context, appProvider, child) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Appearance Section
              _buildSectionHeader(context, 'Appearance'),
              _buildSettingsCard(
                context,
                children: [
                  _buildSwitchTile(
                    context,
                    icon: Icons.dark_mode,
                    iconColor: Colors.indigo,
                    title: 'Dark Mode',
                    subtitle: 'Switch between light and dark theme',
                    value: appProvider.isDarkMode,
                    onChanged: (value) {
                      appProvider.toggleTheme();
                    },
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Privacy & Security
              _buildSectionHeader(context, 'Privacy & Security'),
              _buildSettingsCard(
                context,
                children: [
                  _buildListTile(
                    context,
                    icon: Icons.lock,
                    iconColor: Colors.purple,
                    title: 'Change Password',
                    onTap: () {
                      _showChangePasswordDialog(context);
                    },
                  ),
                  const Divider(height: 1),
                  _buildListTile(
                    context,
                    icon: Icons.privacy_tip,
                    iconColor: Colors.green,
                    title: 'Privacy Policy',
                    onTap: () {
                      _showPrivacyPolicy(context);
                    },
                  ),
                  const Divider(height: 1),
                  _buildListTile(
                    context,
                    icon: Icons.description,
                    iconColor: Colors.amber,
                    title: 'Terms of Service',
                    onTap: () {
                      _showTermsOfService(context);
                    },
                  ),
                ],
              ),

              const SizedBox(height: 24),

              FutureBuilder<bool>(
                future: admin,
                builder: (context, s) {
                  if (s.data != true) return const SizedBox.shrink();
                  return ListTile(
                    title: const Text('Review clinician registrations'),
                    leading: const Icon(Icons.verified_user_outlined),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AdminVerificationScreen(),
                      ),
                    ),
                  );
                },
              ),
              // Account Actions
              _buildSectionHeader(context, 'Account'),
              _buildSettingsCard(
                context,
                children: [
                  _buildListTile(
                    context,
                    icon: Icons.logout,
                    iconColor: AppColors.secondaryCrimsonRed,
                    title: 'Logout',
                    titleColor: AppColors.secondaryCrimsonRed,
                    onTap: () {
                      _showLogoutConfirmation(context, appProvider);
                    },
                  ),
                  if (appProvider.currentUser?.id != 'guest') ...[
                    const Divider(height: 1),
                    _buildListTile(
                      context,
                      icon: Icons.delete_forever,
                      iconColor: Colors.red,
                      title: 'Request account deletion',
                      titleColor: Colors.red,
                      onTap: () {
                        _showDeleteAccountConfirmation(context);
                      },
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 32),

              // Version info
              Center(
                child: Text(
                  'Version 1.0.0',
                  style: TextStyle(
                    color: isDark ? Colors.white54 : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  '© 2026 Connect Well Nepal',
                  style: TextStyle(
                    color: isDark ? Colors.white38 : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white70 : AppColors.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(
    BuildContext context, {
    required List<Widget> children,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2A3A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildListTile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    Color? titleColor,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: titleColor ?? (isDark ? Colors.white : AppColors.textPrimary),
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white54 : AppColors.textSecondary,
              ),
            )
          : null,
      trailing: Icon(
        Icons.chevron_right,
        color: isDark ? Colors.white38 : AppColors.textSecondary,
      ),
      onTap: onTap,
    );
  }

  Widget _buildSwitchTile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SwitchListTile(
      secondary: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: isDark ? Colors.white54 : AppColors.textSecondary,
        ),
      ),
      value: value,
      onChanged: onChanged,
      activeThumbColor: AppColors.secondaryCrimsonRed,
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool isChanging = false;
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.lock_outline, color: AppColors.secondaryCrimsonRed),
              const SizedBox(width: 12),
              const Text('Change Password'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPasswordController,
                  obscureText: obscureCurrent,
                  enabled: !isChanging,
                  decoration: InputDecoration(
                    labelText: 'Current Password',
                    hintText: 'Enter your current password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureCurrent
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          obscureCurrent = !obscureCurrent;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : AppColors.backgroundOffWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : AppColors.dividerGray,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.primaryNavyBlue,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newPasswordController,
                  obscureText: obscureNew,
                  enabled: !isChanging,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    hintText: 'Enter new password (min. 6 characters)',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureNew ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          obscureNew = !obscureNew;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : AppColors.backgroundOffWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : AppColors.dividerGray,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.primaryNavyBlue,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: obscureConfirm,
                  enabled: !isChanging,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    hintText: 'Re-enter new password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureConfirm
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          obscureConfirm = !obscureConfirm;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : AppColors.backgroundOffWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : AppColors.dividerGray,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.primaryNavyBlue,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isChanging ? null : () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDark ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: isChanging
                  ? null
                  : () async {
                      final currentPassword = currentPasswordController.text
                          .trim();
                      final newPassword = newPasswordController.text.trim();
                      final confirmPassword = confirmPasswordController.text
                          .trim();

                      // Validation
                      if (currentPassword.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter your current password'),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      if (newPassword.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter a new password'),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      if (newPassword.length < 6) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Password must be at least 6 characters long',
                            ),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      if (newPassword != confirmPassword) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('New passwords do not match'),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      if (currentPassword == newPassword) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'New password must be different from current password',
                            ),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      setState(() {
                        isChanging = true;
                      });

                      final appProvider = context.read<AppProvider>();
                      final success = await appProvider.changePassword(
                        currentPassword: currentPassword,
                        newPassword: newPassword,
                      );

                      if (context.mounted) {
                        Navigator.pop(context);

                        if (success) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Password changed successfully!'),
                              backgroundColor: AppColors.successGreen,
                              duration: Duration(seconds: 3),
                            ),
                          );
                        } else {
                          final errorMsg =
                              appProvider.lastError ??
                              'Failed to change password. Please try again.';
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(errorMsg),
                              backgroundColor: AppColors.secondaryCrimsonRed,
                              duration: const Duration(seconds: 4),
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondaryCrimsonRed,
                foregroundColor: Colors.white,
              ),
              child: isChanging
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Change Password'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacyPolicy(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Privacy Policy')),
          body: const SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Text(
              'Privacy Policy\n\n'
              'Connect Well Nepal respects your privacy and is committed to protecting your personal data.\n\n'
              '1. Data Collection\nWe collect information you provide directly to us, including name, email, and health-related information.\n\n'
              '2. Data Usage\nYour data is used solely for providing healthcare services and improving your experience.\n\n'
              '3. Data Protection\nWe implement industry-standard security measures to protect your information.\n\n'
              '4. Data Sharing\nWe do not sell or share your personal information with third parties except as required for healthcare services.\n\n'
              '5. Your Rights\nYou have the right to access, correct, or delete your personal data at any time.\n\n'
              'For questions, contact: connectwellnepal@gmail.com',
              style: TextStyle(fontSize: 14, height: 1.6),
            ),
          ),
        ),
      ),
    );
  }

  void _showTermsOfService(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Terms of Service')),
          body: const SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Text(
              'Terms of Service\n\n'
              'Welcome to Connect Well Nepal. By using our app, you agree to these terms.\n\n'
              '1. Services\nConnect Well Nepal provides healthcare appointment booking and health resources.\n\n'
              '2. User Responsibilities\nYou are responsible for maintaining the confidentiality of your account.\n\n'
              '3. Medical Disclaimer\nOur app provides general health information and is not a substitute for professional medical advice.\n\n'
              '4. Limitation of Liability\nConnect Well Nepal is not liable for any damages arising from the use of our services.\n\n'
              '5. Changes to Terms\nWe reserve the right to modify these terms at any time.\n\n'
              'Last updated: December 2026',
              style: TextStyle(fontSize: 14, height: 1.6),
            ),
          ),
        ),
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context, AppProvider appProvider) {
    // Capture navigator before showing dialog
    final navigator = Navigator.of(context);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await appProvider.logout();
                navigator.pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondaryCrimsonRed,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteAccountConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Request account deletion?'),
        content: const Text(
          'This sends a request for review. Your account remains active until the request has been processed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialog);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await Visits.request('requestDeletion');
                messenger.showSnackBar(
                  const SnackBar(content: Text('Deletion request submitted.')),
                );
              } on VisitFailure catch (e) {
                messenger.showSnackBar(SnackBar(content: Text(e.message)));
              }
            },
            child: const Text('Send request'),
          ),
        ],
      ),
    );
  }
}
