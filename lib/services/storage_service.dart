import 'dart:io';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

class StorageService {
  late final FirebaseDatabase _database;

  StorageService() {
    // Initialize with correct database URL for the region
    _database = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL:
          'https://mob-app-2-f0bd0-default-rtdb.asia-southeast1.firebasedatabase.app',
    );
  }

  // Upload profile picture as base64 to Realtime Database
  Future<String> uploadProfilePicture(String uid, File imageFile) async {
    try {
      // Read image file
      var bytes = await imageFile.readAsBytes();
      
      // Check file size BEFORE encoding (max 100KB raw)
      if (bytes.length > 102400) {
        throw Exception(
          'Image too large (${(bytes.length / 1024).toStringAsFixed(1)}KB). '
          'Please use an image smaller than 100KB.',
        );
      }
      
      final base64Image = base64Encode(bytes);
      
      // Base64 will be ~33% larger, so check again
      if (base64Image.length > 150000) {
        throw Exception(
          'Encoded image too large. Please use a smaller image.',
        );
      }
      
      debugPrint('Uploading image (${(bytes.length / 1024).toStringAsFixed(1)}KB)...');
      
      // Store in Realtime Database
      final ref = _database.ref('profile_pictures/$uid');
      await ref.set({
        'image': base64Image,
        'timestamp': DateTime.now().toIso8601String(),
      }).timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw Exception('Upload timeout - check your connection'),
      );
      
      debugPrint('Image uploaded successfully');
      return 'profile_pictures/$uid';
    } catch (e) {
      debugPrint('Error uploading profile picture: $e');
      rethrow;
    }
  }

  // Upload photo to gallery as base64
  Future<String> uploadPhoto(String uid, File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      
      // Check file size BEFORE encoding (max 300KB raw for gallery photos)
      if (bytes.length > 307200) {
        throw Exception(
          'Image too large (${(bytes.length / 1024).toStringAsFixed(1)}KB). '
          'Please use an image smaller than 300KB.',
        );
      }
      
      final base64Image = base64Encode(bytes);
      
      // Base64 will be ~33% larger, so check again
      if (base64Image.length > 500000) {
        throw Exception(
          'Encoded image too large. Please use a smaller image.',
        );
      }
      
      final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}';
      final ref = _database.ref('user_photos/$uid/$fileName');
      await ref.set({
        'image': base64Image,
        'timestamp': DateTime.now().toIso8601String(),
      }).timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw Exception('Upload timeout - check your connection'),
      );
      
      return 'user_photos/$uid/$fileName';
    } catch (e) {
      debugPrint('Error uploading photo: $e');
      rethrow;
    }
  }

  // Upload video as base64 (not recommended for large files)
  Future<String> uploadVideo(String uid, File videoFile) async {
    try {
      final bytes = await videoFile.readAsBytes();
      
      // Only upload if file is under 10MB
      if (bytes.length > 10485760) {
        throw Exception('Video file too large. Maximum 10MB allowed.');
      }
      
      final base64Video = base64Encode(bytes);
      
      final fileName = 'video_${DateTime.now().millisecondsSinceEpoch}';
      final ref = _database.ref('user_videos/$uid/$fileName');
      await ref.set({
        'video': base64Video,
        'timestamp': DateTime.now().toIso8601String(),
      }).timeout(
        const Duration(seconds: 45),
        onTimeout: () => throw Exception('Video upload timeout - check your connection'),
      );
      
      return 'user_videos/$uid/$fileName';
    } catch (e) {
      debugPrint('Error uploading video: $e');
      rethrow;
    }
  }

  Future<void> deleteVideo(String videoPath) async {
    try {
      if (!videoPath.startsWith('user_videos/')) {
        return;
      }
      await _database.ref(videoPath).remove();
    } catch (e) {
      debugPrint('Error deleting video from database: $e');
    }
  }

  // Delete file from database
  Future<void> deleteFile(String filePath) async {
    try {
      await _database.ref(filePath).remove();
    } catch (e) {
      debugPrint('Error deleting file: $e');
    }
  }

  // Delete profile picture
  Future<void> deleteProfilePicture(String uid) async {
    try {
      await _database.ref('profile_pictures/$uid').remove();
    } catch (e) {
      debugPrint('Note: Could not delete old profile picture: $e');
    }
  }

  // Upload with progress tracking (simulated)
  Future<String> uploadPhotoWithProgress(
    String uid,
    File imageFile,
    Function(double) onProgress,
  ) async {
    try {
      onProgress(0.2);
      await Future.delayed(const Duration(milliseconds: 50));
      
      final bytes = await imageFile.readAsBytes();
      
      // Check file size BEFORE encoding (max 300KB raw for gallery photos)
      if (bytes.length > 307200) {
        throw Exception(
          'Image too large (${(bytes.length / 1024).toStringAsFixed(1)}KB). '
          'Please use an image smaller than 300KB.',
        );
      }
      
      onProgress(0.5);
      
      final base64Image = base64Encode(bytes);
      
      // Base64 will be ~33% larger, so check again
      if (base64Image.length > 500000) {
        throw Exception(
          'Encoded image too large. Please use a smaller image.',
        );
      }
      
      onProgress(0.8);
      
      final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}';
      final ref = _database.ref('user_photos/$uid/$fileName');
      await ref.set({
        'image': base64Image,
        'timestamp': DateTime.now().toIso8601String(),
      }).timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw Exception('Upload timeout - check your connection'),
      );
      
      onProgress(1.0);
      return 'user_photos/$uid/$fileName';
    } catch (e) {
      debugPrint('Error uploading photo with progress: $e');
      rethrow;
    }
  }
}
