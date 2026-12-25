import '../services/local_notification_service.dart';
import '../services/visits.dart' show clinicPreview;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/services/auth_service.dart';
import 'package:connect_well_nepal/services/database_service.dart';

/// AppProvider - Central state management for Connect Well Nepal
///
/// Manages:
/// - User authentication state
/// - User roles (patient/doctor)
/// - Email verification
/// - Google Sign-In
/// - Theme mode (dark/light)
/// - App settings
class AppProvider extends ChangeNotifier {
  // Auth service
  final AuthService _authService = AuthService();

  // User state
  UserModel? _currentUser;
  bool _isLoggedIn = false;
  bool _isLoading = false;

  String? _pendingEmail;
  String? _pendingUid; // For Google Sign-In
  String? _pendingName;
  String? _lastError; // Store last error message

  // Theme state
  ThemeMode _themeMode = ThemeMode.light;

  // Settings
  bool _notificationsEnabled = true;
  String _language = 'English';

  // Getters
  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _isLoggedIn;
  bool get isLoading => _isLoading;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get notificationsEnabled => _notificationsEnabled;
  String get language => _language;
  String? get pendingEmail => _pendingEmail;

  // Role-based getters
  bool get isPatient => _currentUser?.isPatient ?? false;
  bool get isDoctor => _currentUser?.isDoctor ?? false;
  bool get isCareProvider => _currentUser?.isCareProvider ?? false;
  bool get isHealthcareProfessional =>
      _currentUser?.isHealthcareProfessional ?? false;
  bool get isGuest => _currentUser?.isGuest ?? false;
  bool get isEmailVerified => _currentUser?.isEmailVerified ?? false;

  /// Get user's display name or default
  String get displayName {
    if (_currentUser != null) {
      return _currentUser!.firstName;
    }
    return 'Guest';
  }

  /// Get user's full name or default
  String get fullName {
    if (_currentUser != null) {
      return _currentUser!.name;
    }
    return 'Guest User';
  }

  String? get lastError => _lastError;
  Future<bool> initiateSignUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final result = await _authService.signUpWithEmail(
        email: email,
        password: password,
        name: name,
        role: role,
        phone: phone,
      );
      _lastError = result.error;
      return result.success;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> completeSignUp({
    String? specialty,
    String? licenseNumber,
    String? qualification,
    int? yearsOfExperience,
    String? hospitalAffiliation,
  }) async {
    final user = _authService.currentUser;
    if (user == null || !user.emailVerified) return false;
    try {
      await DatabaseService().updateUser(user.uid, {
        'specialty': specialty,
        'licenseNumber': licenseNumber,
        'qualification': qualification,
        'yearsOfExperience': yearsOfExperience,
        'hospitalAffiliation': hospitalAffiliation,
      });
      await refreshUser();
      return _currentUser?.licenseNumber != null;
    } catch (_) {
      return false;
    }
  }

  /// Sign up with Google
  Future<Map<String, dynamic>> signInWithGoogle() async {
    _isLoading = true;
    notifyListeners();

    try {
      final authResult = await _authService.signInWithGoogle();

      if (!authResult.success) {
        _isLoading = false;
        notifyListeners();
        return {
          'success': false,
          'error': authResult.error ?? 'Google sign in failed',
        };
      }

      if (authResult.user != null) {
        // Existing user - sign them in
        _currentUser = authResult.user;
        _isLoggedIn = true;
        _isLoading = false;
        notifyListeners();
        return {'success': true, 'needsRoleSelection': false};
      }

      if (authResult.needsRoleSelection) {
        // New user - needs role selection
        _pendingEmail = authResult.pendingEmail;
        _pendingName = authResult.pendingName;
        _pendingUid = authResult.pendingUid;
        _isLoading = false;
        notifyListeners();
        return {
          'success': true,
          'needsRoleSelection': true,
          'email': authResult.pendingEmail,
          'name': authResult.pendingName,
          'photoUrl': authResult.pendingPhotoUrl,
          'uid': authResult.pendingUid,
        };
      }

      _isLoading = false;
      notifyListeners();
      return {'success': false, 'error': 'Unexpected error'};
    } catch (e) {
      debugPrint('Google Sign-In error: $e');
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Complete Google Sign-In with role selection
  Future<bool> completeGoogleSignIn({
    required UserRole role,
    String? phone,
    // Doctor fields
    String? specialty,
    String? licenseNumber,
    String? qualification,
    int? yearsOfExperience,
    String? hospitalAffiliation,
  }) async {
    if (_pendingEmail == null || _pendingName == null) {
      return false;
    }

    // Get UID from pending data or current Firebase user
    String? uid = _pendingUid;
    if (uid == null) {
      final currentFirebaseUser = _authService.currentUser;
      if (currentFirebaseUser == null) {
        debugPrint('❌ No Firebase user found and no pending UID');
        return false;
      }
      uid = currentFirebaseUser.uid;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final authResult = await _authService.completeGoogleSignIn(
        uid: uid,
        name: _pendingName!,
        email: _pendingEmail!,
        role: role,
        photoUrl: _authService.currentUser?.photoURL,
        phone: phone,
        specialty: specialty,
        licenseNumber: licenseNumber,
        qualification: qualification,
        yearsOfExperience: yearsOfExperience,
        hospitalAffiliation: hospitalAffiliation,
      );

      if (authResult.success && authResult.user != null) {
        _currentUser = authResult.user;
        _isLoggedIn = true;
        _clearPendingData();
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        debugPrint('❌ Complete Google signin failed: ${authResult.error}');
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('❌ Complete Google signin error: $e');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Login existing user
  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final authResult = await _authService.signInWithEmail(
        email: email,
        password: password,
      );

      if (authResult.success && authResult.user != null) {
        _currentUser = authResult.user;
        _isLoggedIn = true;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        debugPrint('❌ Login failed: ${authResult.error}');
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('❌ Login error: $e');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Login with Google (for existing users)
  Future<bool> loginWithGoogle() async {
    final result = await signInWithGoogle();
    return result['success'] == true && result['needsRoleSelection'] != true;
  }

  /// Refresh current user data from Firestore
  /// Useful when user data is updated (e.g., admin status changed)
  Future<void> refreshUser() async {
    final firebaseUser = _authService.currentUser;
    if (firebaseUser == null) {
      debugPrint('⚠️ Cannot refresh user: No Firebase user found');
      return;
    }

    try {
      final dbService = DatabaseService();
      final userModel = await dbService.getUser(firebaseUser.uid);
      if (_authService.currentUser?.uid != firebaseUser.uid) return;
      _currentUser = userModel;
      _isLoggedIn = userModel != null;
      notifyListeners();
      debugPrint('✅ User data refreshed successfully');
    } catch (e) {
      debugPrint('❌ Error refreshing user: $e');
    }
  }

  /// Logout user
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _authService.signOut();
      await LocalNotificationService().cancelAllReminders();
    } catch (e) {
      debugPrint('Error signing out: $e');
    }

    _currentUser = null;
    _isLoggedIn = false;
    _clearPendingData();
    _isLoading = false;
    notifyListeners();
  }

  /// Clear pending signup data
  void _clearPendingData() {
    _pendingEmail = null;
    _pendingName = null;
    _pendingUid = null;
    _lastError = null;
  }

  Future<void> updateUserProfile({
    required String name,
    required String phone,
    required String medicalHistory,
  }) async {
    final user = _currentUser;
    if (user == null) throw StateError('Sign in to update your profile.');
    if (name.isEmpty) throw ArgumentError('Name required');
    await DatabaseService().updateUser(user.id, {
      'name': name,
      'phone': phone,
      if (!clinicPreview) 'medicalHistory': medicalHistory,
    });
    await refreshUser();
  }

  Future<void> updateProfileImage(XFile file) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to update your profile photo.');
    final ref = FirebaseStorage.instance.ref('profiles/$uid/avatar');
    await ref.putData(
      await file.readAsBytes(),
      SettableMetadata(contentType: file.mimeType ?? 'image/jpeg'),
    );
    await DatabaseService().updateUser(uid, {
      'profileImageUrl': await ref.getDownloadURL(),
    });
    await refreshUser();
  }

  /// Toggle dark mode
  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    notifyListeners();
  }

  /// Set theme mode
  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  /// Toggle notifications
  void toggleNotifications() {
    _notificationsEnabled = !_notificationsEnabled;
    notifyListeners();
  }

  /// Set language
  void setLanguage(String lang) {
    _language = lang;
    notifyListeners();
  }

  /// Continue as guest
  void continueAsGuest() {
    _currentUser = UserModel(
      id: 'guest',
      name: 'Guest User',
      email: 'guest@connectwell.np',
      role: UserRole.guest,
    );
    _isLoggedIn = true;
    notifyListeners();
  }

  /// Send password reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _authService.sendPasswordResetEmail(email);

      if (success) {
        debugPrint('✅ Password reset email sent to $email');
        _lastError = null; // Clear any previous errors
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _lastError =
            'Failed to send password reset email. Please check if the email is registered.';
        debugPrint('❌ Failed to send password reset email');
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _lastError = 'An error occurred. Please try again later.';
      debugPrint('❌ Error sending password reset email: $e');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Change user password
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final authResult = await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      if (authResult.success) {
        debugPrint('✅ Password changed successfully');
        _lastError = null;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _lastError = authResult.error ?? 'Failed to change password';
        debugPrint('❌ Failed to change password: ${authResult.error}');
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _lastError = 'An error occurred. Please try again.';
      debugPrint('❌ Error changing password: $e');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
