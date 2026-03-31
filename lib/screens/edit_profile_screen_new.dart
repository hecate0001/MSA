import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:moby/models/user_model.dart';
import 'package:moby/services/user_service.dart';

class EditProfileScreen extends StatefulWidget {
  final UserProfile userProfile;

  const EditProfileScreen({
    super.key,
    required this.userProfile,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const String _databaseUrl =
      'https://mob-app-2-f0bd0-default-rtdb.asia-southeast1.firebasedatabase.app';

  late TextEditingController _displayNameController;
  late TextEditingController _bioController;
  final UserService _userService = UserService();
  final ImagePicker _imagePicker = ImagePicker();
  File? _selectedImage;
  bool _isLoading = false;

  String _normalizeDatabasePath(String photoRef) {
    var normalized = photoRef.trim();

    if (normalized.startsWith('http://') || normalized.startsWith('https://')) {
      final uri = Uri.tryParse(normalized);
      if (uri != null) {
        normalized = uri.path;
      }
    }

    if (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }

    if (normalized.endsWith('.json')) {
      normalized = normalized.substring(0, normalized.length - 5);
    }

    final queryIndex = normalized.indexOf('?');
    if (queryIndex >= 0) {
      normalized = normalized.substring(0, queryIndex);
    }

    return normalized;
  }

  @override
  void initState() {
    super.initState();
    _displayNameController =
        TextEditingController(text: widget.userProfile.displayName ?? '');
    _bioController = TextEditingController(text: widget.userProfile.bio ?? '');
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  // Fetch image from Realtime Database by reference
  Future<String?> _fetchImageFromDatabase(String? photoRef) async {
    if (photoRef == null || photoRef.trim().isEmpty) {
      return null;
    }

    try {
      if (photoRef.startsWith('data:image')) {
        final parts = photoRef.split(',');
        return parts.length > 1 ? parts[1] : null;
      }

      final normalizedRef = _normalizeDatabasePath(photoRef);
      final database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _databaseUrl,
      );

      if (!normalizedRef.startsWith('profile_pictures/')) {
        return null;
      }

      final snapshot = await database
          .ref('$normalizedRef/image')
          .get()
          .timeout(const Duration(seconds: 8));

      if (snapshot.exists && snapshot.value != null) {
        final value = snapshot.value;
        if (value is String && value.isNotEmpty) {
          return value;
        }
      }
      return null;
    } on TimeoutException {
      debugPrint('Image fetch timed out');
      return null;
    } catch (e) {
      debugPrint('Error fetching image: $e');
      return null;
    }
  }

  // Helper function to display images from URL or base64
  Widget _buildProfileImage(String? photoUrl) {
    if (photoUrl == null) {
      return const Icon(Icons.person, size: 70, color: Colors.grey);
    }

    // If it's a database reference, fetch the image
    final isRealtimeDbRef = photoUrl.startsWith('profile_pictures/') ||
      photoUrl.startsWith('/') ||
      photoUrl.contains('firebasedatabase.app');

    if (isRealtimeDbRef) {
      return FutureBuilder<String?>(
      key: ValueKey(photoUrl),
        future: _fetchImageFromDatabase(photoUrl),
        builder: (context, snapshot) {
          // Handle errors
          if (snapshot.hasError) {
            debugPrint('Image fetch error: ${snapshot.error}');
            return const Icon(Icons.person, size: 70, color: Colors.grey);
          }

          // Still loading
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              width: 50,
              height: 50,
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }

          // Successfully loaded
          if (snapshot.hasData && snapshot.data != null && snapshot.data!.isNotEmpty) {
            try {
              final bytes = base64Decode(snapshot.data!);
              return Image.memory(bytes, fit: BoxFit.cover);
            } catch (e) {
              debugPrint('Error decoding image: $e');
              return const Icon(Icons.person, size: 70, color: Colors.grey);
            }
          }

          // No data
          return const Icon(Icons.person, size: 70, color: Colors.grey);
        },
      );
    }

    // Check if it's a base64 data URI (fallback)
    if (photoUrl.startsWith('data:image')) {
      try {
        final base64String = photoUrl.split(',')[1];
        final bytes = base64Decode(base64String);
        return Image.memory(bytes, fit: BoxFit.cover);
      } catch (e) {
        debugPrint('Error decoding base64 image: $e');
        return const Icon(Icons.person, size: 70, color: Colors.grey);
      }
    }

    // Regular network URL
    return Image.network(
      photoUrl,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) =>
          const Icon(Icons.person, size: 70, color: Colors.grey),
    );
  }

  Future<void> _selectImage() async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error selecting image: $e')),
      );
    }
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error taking photo: $e')),
      );
    }
  }

  Future<void> _saveProfile() async {
    if (_displayNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Update profile picture if selected
      if (_selectedImage != null) {
        try {
          debugPrint('Starting image upload...');
          await _userService.updateProfilePicture(_selectedImage!);
          debugPrint('Image upload completed');
        } on Exception catch (e) {
          final msg = e.toString();
          throw Exception('Image upload failed: $msg');
        }
      }

      // Update profile information
      await _userService.updateProfile(
        displayName: _displayNameController.text,
        bio: _bioController.text,
      );

      // Brief delay to ensure database sync
      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            duration: Duration(seconds: 2),
          ),
        );
        // Close modal bottom sheet after brief delay
        // Use Future.delayed to ensure snackbar is shown first
        Future.delayed(const Duration(milliseconds: 800), () {
          if (mounted) {
            Navigator.pop(context);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString();
        debugPrint('Profile update error: $errorMsg');
        
        String userMessage = 'Error updating profile';
        if (errorMsg.contains('too large')) {
          userMessage = 'Image is too large. Please use a smaller image (max 300KB).';
        } else if (errorMsg.contains('timeout')) {
          userMessage = 'Upload timeout. Check your internet connection.';
        } else if (errorMsg.contains('Image upload failed')) {
          userMessage = errorMsg;
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(userMessage),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.only(
          top: 20,
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Edit Profile',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Profile picture and form fields
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Profile Picture Section
                Center(
                  child: Stack(
                    children: [
                      Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Theme.of(context).primaryColor.withOpacity(0.1),
                          border: Border.all(
                            color: const Color(0xFFD4AF37),
                            width: 3,
                          ),
                        ),
                        child: _selectedImage != null
                            ? ClipOval(
                                child: Image.file(
                                  _selectedImage!,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : widget.userProfile.photoUrl != null
                                ? ClipOval(
                                    child: _buildProfileImage(widget.userProfile.photoUrl),
                                  )
                                : const Icon(Icons.person,
                                    size: 70, color: Colors.grey),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: PopupMenuButton(
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'gallery',
                              child: Row(
                                children: const [
                                  Icon(Icons.image_outlined),
                                  SizedBox(width: 10),
                                  Text('From Gallery'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'camera',
                              child: Row(
                                children: const [
                                  Icon(Icons.camera_alt_outlined),
                                  SizedBox(width: 10),
                                  Text('Take Photo'),
                                ],
                              ),
                            ),
                          ],
                          onSelected: (value) {
                            if (value == 'gallery') {
                              _selectImage();
                            } else if (value == 'camera') {
                              _takePhoto();
                            }
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFD4AF37), Color(0xFFF0D896)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFD4AF37).withOpacity(0.3),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(10),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Color(0xFF2C1B47),
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                // Form fields...
                TextField(
                  controller: _displayNameController,
                  decoration: InputDecoration(
                    labelText: 'Display Name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _bioController,
                  decoration: InputDecoration(
                    labelText: 'Bio',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  minLines: 3,
                  maxLines: 5,
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Save button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD4AF37),
                  disabledBackgroundColor: Colors.grey,
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Color(0xFF2C1B47)),
                        ),
                      )
                    : const Text(
                        'Save Changes',
                        style: TextStyle(
                          color: Color(0xFF2C1B47),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
