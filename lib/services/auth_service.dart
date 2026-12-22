import 'visits.dart' show clinicPreview;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';
import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/services/database_service.dart';

/// AuthService - Handles all Firebase Authentication operations
///
/// Features:
/// - Email/Password authentication
/// - Google Sign-In
/// - Phone OTP verification
/// - Password reset
/// - User session management
UserRole? clinicInviteRole(Object? value) {
  switch (value) {
    case 'patient':
      return UserRole.patient;
    case 'doctor':
      return UserRole.doctor;
    case 'careProvider':
      return UserRole.careProvider;
    default:
      return null;
  }
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  static const _googleServerClientId = String.fromEnvironment(
    'CWN_GOOGLE_WEB_CLIENT_ID',
  );
  late final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: _googleServerClientId.isEmpty
        ? null
        : _googleServerClientId,
    scopes: ['email', 'profile'],
  );
  final DatabaseService _dbService = DatabaseService();

  // Current Firebase user
  User? get currentUser => _auth.currentUser;

  // Auth state stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Check if user is logged in
  bool get isLoggedIn => currentUser != null;

  /// Sign up with email and password
  Future<AuthResult> signUpWithEmail({
    required String email,
    required String password,
    required String name,
    required UserRole role,
    String? phone,
    // Doctor fields
    String? specialty,
    String? licenseNumber,
    String? qualification,
    int? yearsOfExperience,
    String? hospitalAffiliation,
  }) async {
    try {
      // Create user in Firebase Auth
      final UserCredential credential = await _auth
          .createUserWithEmailAndPassword(email: email, password: password);

      if (credential.user == null) {
        return AuthResult.failure('Failed to create account');
      }

      // Update display name
      await credential.user!.updateDisplayName(name);

      // Create user model
      final userModel = UserModel(
        id: credential.user!.uid,
        name: name,
        email: credential.user!.email ?? email,
        phone: phone,
        role: role,
        isEmailVerified: false,
        specialty: specialty,
        licenseNumber: licenseNumber,
        qualification: qualification,
        yearsOfExperience: yearsOfExperience,
        hospitalAffiliation: hospitalAffiliation,
      );

      await _dbService.createUser(userModel);
      try {
        await credential.user!.sendEmailVerification();
      } on FirebaseAuthException {
        // The verification view provides a retry without recreating the account.
      }
      return AuthResult.success(userModel);
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(_getErrorMessage(e.code));
    } catch (e) {
      debugPrint('SignUp error: $e');
      return AuthResult.failure('An unexpected error occurred');
    }
  }

  /// Sign in with email and password
  Future<AuthResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user == null) {
        return AuthResult.failure('Sign in failed');
      }

      final profile = await _dbService.getUser(credential.user!.uid);
      if (profile == null) {
        if (clinicPreview) await _auth.signOut();
        return AuthResult.failure(
          clinicPreview
              ? 'Your account does not have an invitation.'
              : 'Cannot load profile.',
        );
      }
      return AuthResult.success(profile);
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(_getErrorMessage(e.code));
    } catch (e) {
      debugPrint('SignIn error: $e');
      return AuthResult.failure('An unexpected error occurred');
    }
  }

  /// Sign in with Google
  Future<AuthResult> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final user = (await _auth.signInWithPopup(GoogleAuthProvider())).user!;
        return await _finishGoogleSignIn(user);
      }
      // Trigger Google Sign-In flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        return AuthResult.failure('Google sign in cancelled');
      }

      // Get auth details
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Create credential
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      if (userCredential.user == null) {
        return AuthResult.failure('Google sign in failed');
      }

      return await _finishGoogleSignIn(userCredential.user!);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'account-exists-with-different-credential') {
        return AuthResult.failure(
          'An account already exists. Use your existing sign-in method first.',
        );
      }
      return AuthResult.failure('Google sign-in did not complete. Try again.');
    } catch (_) {
      return AuthResult.failure('Google sign-in did not complete. Try again.');
    }
  }

  Future<AuthResult> _finishGoogleSignIn(User user) async {
    if (user.email == null || (clinicPreview && !user.emailVerified)) {
      await _auth.signOut();
      return AuthResult.failure('Use a Google account with a verified email.');
    }
    final existing = await _dbService.getUser(user.uid);
    if (existing != null) return AuthResult.success(existing);
    if (!clinicPreview) {
      return AuthResult.needsRoleSelection(
        email: user.email!,
        name: user.displayName ?? 'User',
        photoUrl: user.photoURL,
        uid: user.uid,
      );
    }

    // A Google identity proves the email, not clinical status. The invitation
    // determines the role; an applicant cannot make themselves a clinician or admin.
    try {
      await user.getIdToken(true);
      final db = FirebaseFirestore.instance;
      final profile = db.collection('users').doc(user.uid);
      final invitation = db.collection('clinicInvites').doc(user.email!);
      final created = await db.runTransaction<UserModel?>((transaction) async {
        final account = await transaction.get(profile);
        if (account.exists) {
          return UserModel.fromMap({...account.data()!, 'id': user.uid});
        }
        final invite = await transaction.get(invitation);
        final role = clinicInviteRole(invite.data()?['role']);
        if (invite.data()?['enabled'] != true || role == null) return null;
        final display = user.displayName?.trim() ?? '';
        final name = display.isEmpty
            ? 'New member'
            : (display.length > 150 ? display.substring(0, 150) : display);
        final record = UserModel(
          id: user.uid,
          name: name,
          email: user.email!,
          role: role,
          isEmailVerified: true,
        );
        transaction.set(profile, {
          'id': record.id,
          'name': record.name,
          'email': record.email,
          'role': record.role.name,
          'createdAt': record.createdAt.toIso8601String(),
          'isEmailVerified': true,
          'isVerifiedDoctor': false,
          'isAdmin': false,
          'isAvailableNow': false,
        });
        return record;
      });
      if (created != null) return AuthResult.success(created);
    } catch (_) {
      // A missing or disabled invitation or a denied read must fail closed.
    }
    await _auth.signOut();
    if (!kIsWeb) await _googleSignIn.signOut();
    return AuthResult.failure(
      'Your Google account does not have an active invitation.',
    );
  }

  /// Complete Google sign-in with role selection
  Future<AuthResult> completeGoogleSignIn({
    required String uid,
    required String name,
    required String email,
    required UserRole role,
    String? photoUrl,
    String? phone,
    String? specialty,
    String? licenseNumber,
    String? qualification,
    int? yearsOfExperience,
    String? hospitalAffiliation,
  }) async {
    try {
      final userModel = UserModel(
        id: uid,
        name: name,
        email: email,
        phone: phone,
        profileImageUrl: photoUrl,
        role: role,
        isEmailVerified: true, // Google accounts are verified
        specialty: specialty,
        licenseNumber: licenseNumber,
        qualification: qualification,
        yearsOfExperience: yearsOfExperience,
        hospitalAffiliation: hospitalAffiliation,
      );

      await _dbService.createUser(userModel);
      return AuthResult.success(userModel);
    } catch (e) {
      debugPrint('Complete Google SignIn error: $e');
      return AuthResult.failure('Failed to complete registration');
    }
  }

  /// Send password reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      debugPrint('✅ Password reset email sent to $email');
      return true;
    } on FirebaseAuthException catch (e) {
      debugPrint('❌ Password reset error: ${e.code} - ${e.message}');
      return false;
    } catch (e) {
      debugPrint('❌ Password reset error: $e');
      return false;
    }
  }

  /// Change user password
  /// Requires re-authentication for security
  Future<AuthResult> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = currentUser;
      if (user == null || user.email == null) {
        return AuthResult.failure('No user logged in');
      }

      // Re-authenticate user with current password
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );

      await user.reauthenticateWithCredential(credential);

      // Update password
      await user.updatePassword(newPassword);

      debugPrint('✅ Password changed successfully');
      return AuthResult.success(
        await _dbService.getUser(user.uid) ??
            UserModel(
              id: user.uid,
              name: user.displayName ?? 'User',
              email: user.email!,
              isEmailVerified: user.emailVerified,
            ),
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(_getErrorMessage(e.code));
    } catch (e) {
      debugPrint('Change password error: $e');
      return AuthResult.failure('Failed to change password. Please try again.');
    }
  }

  /// Send email verification
  Future<bool> sendEmailVerification() async {
    try {
      await currentUser?.sendEmailVerification();
      return true;
    } catch (e) {
      debugPrint('Email verification error: $e');
      return false;
    }
  }

  /// Check if email is verified
  Future<bool> checkEmailVerified() async {
    await currentUser?.reload();
    return currentUser?.emailVerified ?? false;
  }

  /// Phone number verification
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
    required Function(String error) onError,
    required Function(UserModel user) onAutoVerified,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        verificationCompleted: (PhoneAuthCredential credential) async {
          // Auto-verification on Android
          final userCredential = await _auth.signInWithCredential(credential);
          if (userCredential.user != null) {
            final user = await _dbService.getUser(userCredential.user!.uid);
            if (user != null) {
              onAutoVerified(user);
            }
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          onError(_getErrorMessage(e.code));
        },
        codeSent: (String verificationId, int? resendToken) {
          onCodeSent(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {},
      );
    } catch (e) {
      onError('Phone verification failed');
    }
  }

  /// Verify phone OTP
  Future<AuthResult> verifyPhoneOTP({
    required String verificationId,
    required String otp,
  }) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otp,
      );

      final userCredential = await _auth.signInWithCredential(credential);

      if (userCredential.user == null) {
        return AuthResult.failure('Verification failed');
      }

      final user = await _dbService.getUser(userCredential.user!.uid);
      if (user != null) {
        return AuthResult.success(user);
      }

      return AuthResult.needsRoleSelection(
        email: userCredential.user!.email ?? '',
        name: userCredential.user!.displayName ?? 'User',
        uid: userCredential.user!.uid,
      );
    } catch (e) {
      return AuthResult.failure('Invalid verification code');
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      if (!kIsWeb) await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Sign out error: $e');
    }
  }

  /// Delete user account
  Future<bool> deleteAccount() async {
    try {
      final uid = currentUser?.uid;
      if (uid != null) {
        await _dbService.deleteUser(uid);
        await currentUser?.delete();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Delete account error: $e');
      return false;
    }
  }

  /// Get user-friendly error message
  String _getErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email';
      case 'wrong-password':
        return 'Incorrect password';
      case 'invalid-credential':
        return 'Incorrect email or password';
      case 'email-already-in-use':
        return 'An account already exists with this email';
      case 'invalid-email':
        return 'Invalid email address';
      case 'weak-password':
        return 'Password is too weak';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled';
      case 'user-disabled':
        return 'This account has been disabled';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later';
      case 'invalid-verification-code':
        return 'Invalid verification code';
      case 'invalid-verification-id':
        return 'Verification expired. Please try again';
      default:
        debugPrint('Unhandled Firebase Auth error code: $code');
        return 'An error occurred. Please try again';
    }
  }
}

/// Result class for auth operations
class AuthResult {
  final bool success;
  final UserModel? user;
  final String? error;
  final bool needsRoleSelection;
  final String? pendingEmail;
  final String? pendingName;
  final String? pendingPhotoUrl;
  final String? pendingUid;

  AuthResult._({
    required this.success,
    this.user,
    this.error,
    this.needsRoleSelection = false,
    this.pendingEmail,
    this.pendingName,
    this.pendingPhotoUrl,
    this.pendingUid,
  });

  factory AuthResult.success(UserModel user) {
    return AuthResult._(success: true, user: user);
  }

  factory AuthResult.failure(String error) {
    return AuthResult._(success: false, error: error);
  }

  factory AuthResult.needsRoleSelection({
    required String email,
    required String name,
    String? photoUrl,
    required String uid,
  }) {
    return AuthResult._(
      success: true,
      needsRoleSelection: true,
      pendingEmail: email,
      pendingName: name,
      pendingPhotoUrl: photoUrl,
      pendingUid: uid,
    );
  }
}
