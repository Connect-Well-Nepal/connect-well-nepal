import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/visits.dart' show clinicPreview;
import 'package:provider/provider.dart';
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/screens/verification_screen.dart';
import 'package:connect_well_nepal/screens/doctor_registration_screen.dart';
import 'package:connect_well_nepal/screens/main_screen.dart';
import 'package:connect_well_nepal/utils/colors.dart';

/// AuthScreen - Login and Signup screen
///
/// Features:
/// - Role selection (Patient/Doctor/Care Provider)
/// - Toggle between Login and Signup modes
/// - Google Sign-In
/// - Email verification for signup
/// - Guest access option
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  bool _isLogin = true;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  UserRole _selectedRole = UserRole.patient;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    setState(() {
      _isLogin = !_isLogin;
    });
    _animationController.reset();
    _animationController.forward();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final appProvider = context.read<AppProvider>();

    if (_isLogin) {
      // Login flow
      final success = await appProvider.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (mounted && success) {
        final invited = appProvider.currentUser;
        if (clinicPreview &&
            invited != null &&
            FirebaseAuth.instance.currentUser?.emailVerified != true) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => VerificationScreen(
                email: invited.email,
                role: invited.role,
                inviteOnly: true,
              ),
            ),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const MainScreen()),
          );
        }
      } else if (mounted) {
        _showErrorSnackBar(
          clinicPreview
              ? 'Could not sign in. Use your invited email or reset your password.'
              : 'Login failed. Please check your credentials.',
        );
      }
    } else {
      // Signup flow - initiate verification
      final success = await appProvider.initiateSignUp(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        role: _selectedRole,
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
      );

      if (mounted && success) {
        // Show success message immediately
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Account created! Please check your email (${_emailController.text.trim()}) for the verification link.',
            ),
            backgroundColor: AppColors.successGreen,
            duration: const Duration(seconds: 4),
          ),
        );

        // Navigate to verification screen
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VerificationScreen(
              email: _emailController.text.trim(),
              role: _selectedRole,
            ),
          ),
        );
      } else if (mounted) {
        final errorMsg =
            appProvider.lastError ??
            'Failed to send verification code. Please try again.';
        _showErrorSnackBar(errorMsg);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final appProvider = context.read<AppProvider>();
    final result = await appProvider.signInWithGoogle();

    if (!mounted) return;

    if (result['success'] == true) {
      if (result['needsRoleSelection'] == true) {
        // Show role selection dialog for new users
        _showRoleSelectionDialog(
          email: result['email'],
          name: result['name'],
          photoUrl: result['photoUrl'],
        );
      } else {
        // Existing user, go to main screen
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainScreen()),
        );
      }
    } else {
      _showErrorSnackBar(result['error'] ?? 'Google Sign-In failed');
    }
  }

  void _showRoleSelectionDialog({
    required String email,
    String? name,
    String? photoUrl,
  }) {
    UserRole selectedRole = UserRole.patient;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;

            return Container(
              padding: EdgeInsets.fromLTRB(
                24,
                24,
                24,
                24 + MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E2A3A) : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Profile info
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundImage: photoUrl != null
                            ? NetworkImage(photoUrl)
                            : null,
                        backgroundColor: AppColors.primaryNavyBlue.withValues(
                          alpha: 0.1,
                        ),
                        child: photoUrl == null
                            ? const Icon(Icons.person, size: 30)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name ?? 'Welcome!',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              email,
                              style: TextStyle(
                                fontSize: 14,
                                color: isDark
                                    ? Colors.white54
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'I am a...',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.primaryNavyBlue,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Role options
                  _buildRoleOptionTile(
                    role: UserRole.patient,
                    selectedRole: selectedRole,
                    icon: Icons.person,
                    title: 'Patient',
                    subtitle: 'Looking for healthcare services',
                    onTap: () {
                      setModalState(() {
                        selectedRole = UserRole.patient;
                      });
                    },
                  ),

                  const SizedBox(height: 12),

                  _buildRoleOptionTile(
                    role: UserRole.doctor,
                    selectedRole: selectedRole,
                    icon: Icons.medical_services,
                    title: 'Doctor',
                    subtitle: 'Licensed medical practitioner',
                    onTap: () {
                      setModalState(() {
                        selectedRole = UserRole.doctor;
                      });
                    },
                  ),

                  const SizedBox(height: 12),

                  _buildRoleOptionTile(
                    role: UserRole.careProvider,
                    selectedRole: selectedRole,
                    icon: Icons.health_and_safety,
                    title: 'Care Provider',
                    subtitle: 'Nurse, therapist, or other healthcare worker',
                    onTap: () {
                      setModalState(() {
                        selectedRole = UserRole.careProvider;
                      });
                    },
                  ),

                  const SizedBox(height: 24),

                  // Continue button
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () async {
                        // Capture references before popping dialog
                        final navigator = Navigator.of(this.context);
                        final appProvider = this.context.read<AppProvider>();
                        final role = selectedRole;

                        Navigator.pop(context);

                        if (role == UserRole.patient) {
                          // Direct registration for patients
                          final success = await appProvider
                              .completeGoogleSignIn(role: role);

                          if (mounted && success) {
                            navigator.pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const MainScreen(),
                              ),
                            );
                          }
                        } else {
                          // Doctor/Care Provider needs additional info

                          if (mounted) {
                            navigator.push(
                              MaterialPageRoute(
                                builder: (_) => DoctorRegistrationScreen(
                                  google: true,
                                  role: role,
                                ),
                              ),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondaryCrimsonRed,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Continue',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRoleOptionTile({
    required UserRole role,
    required UserRole selectedRole,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = role == selectedRole;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.secondaryCrimsonRed.withValues(alpha: 0.1)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : AppColors.backgroundOffWhite),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.secondaryCrimsonRed
                : (isDark ? Colors.white12 : AppColors.dividerGray),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.secondaryCrimsonRed.withValues(alpha: 0.2)
                    : (isDark
                          ? Colors.white12
                          : Colors.grey.withValues(alpha: 0.1)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? AppColors.secondaryCrimsonRed
                    : (isDark ? Colors.white54 : AppColors.textSecondary),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white54 : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppColors.secondaryCrimsonRed,
              ),
          ],
        ),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.secondaryCrimsonRed,
      ),
    );
  }

  /// Show password reset dialog
  void _showPasswordResetDialog(BuildContext context) {
    final emailController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool isSending = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.lock_reset, color: AppColors.secondaryCrimsonRed),
              const SizedBox(width: 12),
              const Text('Reset Password'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter your email address and we\'ll send you a link to reset your password.',
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email',
                  hintText: 'Enter your email',
                  prefixIcon: const Icon(Icons.email_outlined),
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
          actions: [
            TextButton(
              onPressed: isSending ? null : () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDark ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: isSending
                  ? null
                  : () async {
                      final email = emailController.text.trim();
                      if (email.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter your email address'),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      if (!email.contains('@')) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter a valid email address'),
                            backgroundColor: AppColors.secondaryCrimsonRed,
                          ),
                        );
                        return;
                      }

                      setState(() {
                        isSending = true;
                      });

                      final appProvider = context.read<AppProvider>();
                      final success = await appProvider.sendPasswordResetEmail(
                        email,
                      );

                      if (context.mounted) {
                        Navigator.pop(context);

                        if (success) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Password reset email sent to $email\n\nPlease check your inbox and click the link to reset your password.',
                              ),
                              backgroundColor: AppColors.successGreen,
                              duration: const Duration(seconds: 5),
                            ),
                          );
                        } else {
                          final errorMsg =
                              appProvider.lastError ??
                              'Failed to send password reset email. Please try again.';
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
              child: isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Send Reset Link'),
            ),
          ],
        ),
      ),
    );
  }

  void _continueAsGuest() {
    context.read<AppProvider>().continueAsGuest();
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const MainScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        height: size.height,
        color: isDark ? const Color(0xff101c2a) : const Color(0xff172e4a),
        alignment: Alignment.center,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 510),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: 24,
                vertical: _isLogin ? 0 : 8,
              ),
              child: Column(
                children: [
                  SizedBox(height: _isLogin ? 30 : 16),

                  // Logo and App Name
                  _buildHeader(),
                  if (clinicPreview && kIsWeb)
                    TextButton.icon(
                      onPressed: () async {
                        final opened = await launchUrl(
                          Uri.base.resolve('/welcome/'),
                          webOnlyWindowName: '_self',
                        );
                        if (!opened && mounted) {
                          _showErrorSnackBar('Could not open the website.');
                        }
                      },
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      label: const Text(
                        'Back to website',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),

                  SizedBox(height: _isLogin ? 30 : 16),

                  // Form Card
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Container(
                      padding: EdgeInsets.all(_isLogin ? 24 : 20),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2A3A) : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Title
                            Text(
                              _isLogin ? 'Sign in' : 'Create Account',
                              style: TextStyle(
                                fontSize: _isLogin ? 26 : 22,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.primaryNavyBlue,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            if (_isLogin) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Manage visits and join consultations',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: isDark
                                      ? Colors.white70
                                      : AppColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],

                            SizedBox(height: _isLogin ? 24 : 16),

                            // Role Selection (Signup only)
                            if (!_isLogin) ...[
                              Text(
                                'I am a...',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? Colors.white70
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildRoleSelector(),
                              const SizedBox(height: 14),
                            ],

                            // Name field (Signup only)
                            if (!_isLogin) ...[
                              _buildTextField(
                                controller: _nameController,
                                label: 'Full Name',
                                icon: Icons.person_outline,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your name';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Email field
                            _buildTextField(
                              controller: _emailController,
                              label: 'Email',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your email';
                                }
                                if (!value.contains('@')) {
                                  return 'Please enter a valid email';
                                }
                                return null;
                              },
                            ),

                            SizedBox(height: _isLogin ? 16 : 12),

                            // Phone field removed from signup - users can add later in profile

                            // Password field
                            _buildTextField(
                              controller: _passwordController,
                              label: 'Password',
                              icon: Icons.lock_outline,
                              obscureText: _obscurePassword,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: AppColors.textSecondary,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your password';
                                }
                                if (value.length < 6) {
                                  return 'Password must be at least 6 characters';
                                }
                                return null;
                              },
                            ),

                            // Confirm Password (Signup only)
                            if (!_isLogin) ...[
                              const SizedBox(height: 12),
                              _buildTextField(
                                controller: _confirmPasswordController,
                                label: 'Confirm Password',
                                icon: Icons.lock_outline,
                                obscureText: _obscureConfirmPassword,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureConfirmPassword =
                                          !_obscureConfirmPassword;
                                    });
                                  },
                                ),
                                validator: (value) {
                                  if (value != _passwordController.text) {
                                    return 'Passwords do not match';
                                  }
                                  return null;
                                },
                              ),
                            ],

                            // Forgot Password (Login only)
                            if (_isLogin) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      _showPasswordResetDialog(context),
                                  child: const Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: AppColors.secondaryCrimsonRed,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],

                            SizedBox(height: _isLogin ? 20 : 16),

                            // Submit Button
                            Consumer<AppProvider>(
                              builder: (context, provider, child) {
                                return ElevatedButton(
                                  onPressed: provider.isLoading
                                      ? null
                                      : _handleSubmit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        AppColors.secondaryCrimsonRed,
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(
                                      vertical: _isLogin ? 16 : 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    elevation: 4,
                                  ),
                                  child: provider.isLoading
                                      ? const SizedBox(
                                          height: 24,
                                          width: 24,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          _isLogin
                                              ? 'Sign In'
                                              : 'Create Account',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                );
                              },
                            ),

                            SizedBox(height: _isLogin ? 20 : 14),

                            if (clinicPreview) ...[
                              const Text(
                                'Accounts are by invitation. Continue with your invited Google account, or use Forgot Password to set a password for an existing email account.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              _buildGoogleSignInButton(isDark),
                            ] else ...[
                              // OR Divider
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 1,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.transparent,
                                            isDark
                                                ? Colors.white30
                                                : AppColors.dividerGray,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.1)
                                          : AppColors.backgroundOffWhite,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'or continue with',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark
                                            ? Colors.white60
                                            : AppColors.textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Container(
                                      height: 1,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            isDark
                                                ? Colors.white30
                                                : AppColors.dividerGray,
                                            Colors.transparent,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: _isLogin ? 20 : 14),

                              // Google Sign-In Button
                              _buildGoogleSignInButton(isDark),

                              SizedBox(height: _isLogin ? 16 : 12),

                              // Toggle Login/Signup
                              Wrap(
                                alignment: WrapAlignment.center,
                                children: [
                                  Text(
                                    _isLogin
                                        ? "Don't have an account? "
                                        : 'Already have an account? ',
                                    style: TextStyle(
                                      fontSize: _isLogin ? 14 : 13,
                                      color: isDark
                                          ? Colors.white70
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _toggleMode,
                                    child: Text(
                                      _isLogin ? 'Sign Up' : 'Sign In',
                                      style: TextStyle(
                                        fontSize: _isLogin ? 14 : 13,
                                        color: AppColors.secondaryCrimsonRed,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: _isLogin ? 20 : 14),

                  // Continue as Guest
                  if (!clinicPreview)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: _isLogin ? 12 : 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: InkWell(
                        onTap: _continueAsGuest,
                        borderRadius: BorderRadius.circular(30),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Continue as Guest',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: _isLogin ? 15 : 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white.withValues(alpha: 0.9),
                              size: _isLogin ? 18 : 16,
                            ),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 22),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() => const Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(Icons.health_and_safety_outlined, color: Colors.white, size: 30),
      SizedBox(width: 10),
      Text(
        'Connect Well Nepal',
        style: TextStyle(
          color: Colors.white,
          fontSize: 21,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _buildRoleSelector() {
    return Row(
      children: [
        Expanded(
          child: _buildRoleChip(
            role: UserRole.patient,
            icon: Icons.person,
            label: 'Patient',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildRoleChip(
            role: UserRole.doctor,
            icon: Icons.medical_services,
            label: 'Doctor',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildRoleChip(
            role: UserRole.careProvider,
            icon: Icons.health_and_safety,
            label: 'Care\nProvider',
          ),
        ),
      ],
    );
  }

  Widget _buildRoleChip({
    required UserRole role,
    required IconData icon,
    required String label,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = _selectedRole == role;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedRole = role;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.secondaryCrimsonRed.withValues(alpha: 0.15)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : AppColors.backgroundOffWhite),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.secondaryCrimsonRed
                : (isDark ? Colors.white12 : AppColors.dividerGray),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected
                  ? AppColors.secondaryCrimsonRed
                  : (isDark ? Colors.white54 : AppColors.textSecondary),
              size: 24,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? AppColors.secondaryCrimsonRed
                    : (isDark ? Colors.white70 : AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      style: TextStyle(color: isDark ? Colors.white : AppColors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: isDark ? Colors.white60 : AppColors.textSecondary,
        ),
        prefixIcon: Icon(
          icon,
          color: isDark ? Colors.white60 : AppColors.textSecondary,
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.1)
            : AppColors.backgroundOffWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark ? Colors.white24 : AppColors.dividerGray,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AppColors.secondaryCrimsonRed,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.secondaryCrimsonRed),
        ),
      ),
    );
  }

  /// Build a beautiful Google Sign-In button with custom logo
  Widget _buildGoogleSignInButton(bool isDark) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _handleGoogleSignIn,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2D3B4E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? Colors.white24 : const Color(0xFFE0E0E0),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Google Logo
              const _GoogleLogo(size: 22),
              const SizedBox(width: 12),
              Text(
                'Continue with Google',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF3C4043),
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Google "G" logo widget with official colors
class _GoogleLogo extends StatelessWidget {
  final double size;

  const _GoogleLogo({this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          // Colored ring segments
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                startAngle: 0.0,
                endAngle: 6.28,
                colors: const [
                  Color(0xFFEA4335), // Red
                  Color(0xFFEA4335),
                  Color(0xFFFBBC05), // Yellow
                  Color(0xFFFBBC05),
                  Color(0xFF34A853), // Green
                  Color(0xFF34A853),
                  Color(0xFF4285F4), // Blue
                  Color(0xFF4285F4),
                  Color(0xFFEA4335), // Red (close the loop)
                ],
                stops: const [0.0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1.0, 1.0],
              ),
            ),
          ),
          // White center
          Center(
            child: Container(
              width: size * 0.6,
              height: size * 0.6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
          // Blue bar (arm of G) with cutout
          Positioned(
            top: size * 0.35,
            right: 0,
            child: Container(
              width: size * 0.55,
              height: size * 0.3,
              color: const Color(0xFF4285F4),
            ),
          ),
          // White rectangle to create the opening
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              width: size * 0.5,
              height: size * 0.35,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
