import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:connect_well_nepal/models/user_model.dart';

/// DatabaseService - Handles all Firestore database operations
///
/// Collections:
/// - users: User profiles (patients, doctors, care providers)
/// - appointments: Appointment records
/// - consultations: Consultation history
/// - reviews: Doctor reviews and ratings
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  FirebaseFirestore? _db;

  /// Get Firestore instance (lazy initialization with error handling)
  FirebaseFirestore? get _firestore {
    if (_db == null) {
      try {
        _db = FirebaseFirestore.instance;
      } catch (e) {
        debugPrint('Firebase not initialized: $e');
        return null;
      }
    }
    return _db;
  }

  // Collection references (lazy-loaded with error handling)
  CollectionReference get _usersCollection {
    final db = _firestore;
    if (db == null) {
      throw Exception('Firebase not initialized');
    }
    return db.collection('users');
  }

  /// Check if Firebase is available
  bool get isFirebaseAvailable {
    return _firestore != null;
  }

  // ============== USER OPERATIONS ==============

  /// Create a new user document
  Future<void> createUser(UserModel user) async {
    try {
      await _usersCollection.doc(user.id).set(user.toMap());
      debugPrint('✅ User created in Firestore: ${user.id} (${user.email})');
      debugPrint('   Role: ${user.role}, Verified: ${user.isEmailVerified}');
    } catch (e) {
      debugPrint('❌ Error creating user in Firestore: $e');
      rethrow;
    }
  }

  /// Get user by ID
  Future<UserModel?> getUser(String userId) async {
    try {
      final doc = await _usersCollection.doc(userId).get();
      if (doc.exists) {
        return UserModel.fromMap({
          ...doc.data() as Map<String, dynamic>,
          'id': doc.id,
        });
      }
      return null;
    } catch (e) {
      debugPrint('Error getting user: $e');
      return null;
    }
  }

  /// Update user document
  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    try {
      await _usersCollection.doc(userId).update(data);
      debugPrint('User updated: $userId');
    } catch (e) {
      debugPrint('Error updating user: $e');
      rethrow;
    }
  }

  /// Delete user document
  Future<void> deleteUser(String userId) async {
    try {
      await _usersCollection.doc(userId).delete();
      debugPrint('User deleted: $userId');
    } catch (e) {
      debugPrint('Error deleting user: $e');
      rethrow;
    }
  }

  /// Get pending doctor verifications (for admin)
  Future<List<UserModel>> getPendingDoctorVerifications() async {
    try {
      final querySnapshot = await _usersCollection
          .where('role', whereIn: ['doctor', 'careProvider'])
          .where('isVerifiedDoctor', isEqualTo: false)
          .get();

      return querySnapshot.docs
          .map(
            (doc) => UserModel.fromMap({
              ...doc.data() as Map<String, dynamic>,
              'id': doc.id,
            }),
          )
          .toList();
    } catch (e) {
      debugPrint('Error getting pending verifications: $e');
      rethrow;
    }
  }

  /// Get all doctors and care providers (pending and verified) for the admin console.
  /// Matches firestore.invite-preview.rules allow list for admin().
  Future<List<UserModel>> getCliniciansForAdmin() async {
    try {
      final querySnapshot = await _usersCollection
          .where('role', whereIn: ['doctor', 'careProvider'])
          .get();

      return querySnapshot.docs
          .map(
            (doc) => UserModel.fromMap({
              ...doc.data() as Map<String, dynamic>,
              'id': doc.id,
            }),
          )
          .toList();
    } catch (e) {
      debugPrint('Error getting clinicians for admin: $e');
      rethrow;
    }
  }

  /// Verify a doctor (admin action)
  Future<void> verifyDoctor(String doctorId) async {
    try {
      await _usersCollection.doc(doctorId).update({
        'isVerifiedDoctor': true,
        'verifiedAt': FieldValue.serverTimestamp(),
      });
      debugPrint('Doctor verified: $doctorId');
    } catch (e) {
      debugPrint('Error verifying doctor: $e');
      rethrow;
    }
  }
}
