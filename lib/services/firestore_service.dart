import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:moby/models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String usersCollection = 'users';

  // Create user profile
  Future<void> createUserProfile(UserProfile userProfile) async {
    try {
      await _db
          .collection(usersCollection)
          .doc(userProfile.uid)
          .set(userProfile.toJson());
    } catch (e) {
      rethrow;
    }
  }

  // Get user profile
  Future<UserProfile?> getUserProfile(String uid) async {
    try {
      final doc = await _db.collection(usersCollection).doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return UserProfile.fromJson(doc.data()!);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  // Stream of user profile
  Stream<UserProfile?> getUserProfileStream(String uid) {
    return _db.collection(usersCollection).doc(uid).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return UserProfile.fromJson(doc.data()!);
      }
      return null;
    });
  }

  // Update user profile
  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    try {
      data['updatedAt'] = DateTime.now().toIso8601String();
      await _db.collection(usersCollection).doc(uid).update(data);
    } catch (e) {
      rethrow;
    }
  }

  // Add photo URL to user profile
  Future<void> addPhotoUrl(String uid, String photoUrl) async {
    try {
      debugPrint('Adding photoUrl to Firestore - UID: $uid, PhotoURL: $photoUrl');
      
      await _db.collection(usersCollection).doc(uid).update({
        'photoUrls': FieldValue.arrayUnion([photoUrl]),
        'updatedAt': DateTime.now().toIso8601String(),
      });
      
      debugPrint('PhotoUrl added successfully to Firestore');
    } catch (e) {
      debugPrint('Error adding photoUrl to Firestore: $e');
      rethrow;
    }
  }

  // Add video URL to user profile
  Future<void> addVideoUrl(String uid, String videoUrl) async {
    try {
      await _db.collection(usersCollection).doc(uid).update({
        'videoUrls': FieldValue.arrayUnion([videoUrl]),
        'updatedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      rethrow;
    }
  }

  // Remove photo URL from user profile
  Future<void> removePhotoUrl(String uid, String photoUrl) async {
    try {
      await _db.collection(usersCollection).doc(uid).update({
        'photoUrls': FieldValue.arrayRemove([photoUrl]),
        'updatedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      rethrow;
    }
  }

  // Remove video URL from user profile
  Future<void> removeVideoUrl(String uid, String videoUrl) async {
    try {
      await _db.collection(usersCollection).doc(uid).update({
        'videoUrls': FieldValue.arrayRemove([videoUrl]),
        'updatedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      rethrow;
    }
  }

  // Delete user profile
  Future<void> deleteUserProfile(String uid) async {
    try {
      await _db.collection(usersCollection).doc(uid).delete();
    } catch (e) {
      rethrow;
    }
  }
}
