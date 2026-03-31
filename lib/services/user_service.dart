import 'dart:io';
import 'package:flutter/material.dart';
import 'package:moby/models/user_model.dart';
import 'package:moby/services/auth_service.dart';
import 'package:moby/services/firestore_service.dart';
import 'package:moby/services/storage_service.dart';

class UserService {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();

  // Get current user UID
  String? get currentUserUid => _authService.currentUser?.uid;

  // Get current user profile stream
  Stream<UserProfile?> getCurrentUserProfile() {
    final uid = currentUserUid;
    if (uid == null) return Stream.value(null);
    return _firestoreService.getUserProfileStream(uid);
  }

  // Create initial user profile after signup
  Future<void> createInitialUserProfile(String uid, String email) async {
    final userProfile = UserProfile(
      uid: uid,
      email: email,
      createdAt: DateTime.now(),
    );
    await _firestoreService.createUserProfile(userProfile);
  }

  // Update profile information
  Future<void> updateProfile({
    required String displayName,
    required String bio,
  }) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    await _authService.updateDisplayName(displayName);
    await _firestoreService.updateUserProfile(uid, {
      'displayName': displayName,
      'bio': bio,
    });
  }

  // Update profile picture
  Future<void> updateProfilePicture(File imageFile) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    try {
      // Delete old profile picture (fail silently if it doesn't exist)
      await _storageService.deleteProfilePicture(uid);
    } catch (e) {
      // Continue anyway - file may not exist for new users
      debugPrint('Old picture deletion info: $e');
    }

    // Upload new profile picture
    final photoUrl = await _storageService.uploadProfilePicture(uid, imageFile);

    // Update Firestore only (base64 is too long for Firebase Auth)
    // The image is stored in Realtime Database via storage_service
    await _firestoreService.updateUserProfile(uid, {
      'photoUrl': photoUrl,
    });
  }

  // Add photo to gallery
  Future<void> addPhoto(File imageFile) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    final photoUrl = await _storageService.uploadPhoto(uid, imageFile);
    await _firestoreService.addPhotoUrl(uid, photoUrl);
  }

  // Add photo with progress tracking
  Future<void> addPhotoWithProgress(
    File imageFile,
    Function(double) onProgress,
  ) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    debugPrint('Starting photo upload for user: $uid');
    
    final photoUrl =
        await _storageService.uploadPhotoWithProgress(uid, imageFile, onProgress);
    
    debugPrint('Photo uploaded, saving reference to Firestore: $photoUrl');
    
    await _firestoreService.addPhotoUrl(uid, photoUrl);
    
    debugPrint('Photo reference saved to Firestore successfully');
  }

  // Add video
  Future<void> addVideo(File videoFile) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    final videoUrl = await _storageService.uploadVideo(uid, videoFile);
    await _firestoreService.addVideoUrl(uid, videoUrl);
  }

  // Remove photo
  Future<void> removePhoto(String photoUrl) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    await _firestoreService.removePhotoUrl(uid, photoUrl);
    // Optionally delete from storage
  }

  // Remove video
  Future<void> removeVideo(String videoUrl) async {
    final uid = currentUserUid;
    if (uid == null) throw Exception('User not logged in');

    await _storageService.deleteVideo(videoUrl);
    await _firestoreService.removeVideoUrl(uid, videoUrl);
  }
}
