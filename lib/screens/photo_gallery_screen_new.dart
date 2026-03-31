import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:moby/services/user_service.dart';
import 'package:moby/services/firestore_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';

class PhotoGalleryScreen extends StatefulWidget {
  final List<String> photoUrls;

  const PhotoGalleryScreen({
    super.key,
    required this.photoUrls,
  });

  @override
  State<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends State<PhotoGalleryScreen> {
  final UserService _userService = UserService();
  final ImagePicker _imagePicker = ImagePicker();
  late List<String> _photoUrls;
  bool _isLoading = false;
  double _uploadProgress = 0;

  @override
  void initState() {
    super.initState();
    _photoUrls = List.from(widget.photoUrls);
  }

  // Fetch image from Realtime Database using reference path
  Future<Image> _fetchImageFromDatabase(String photoRef) async {
    try {
      debugPrint('Fetching image from database: $photoRef');
      
      final database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: 'https://mob-app-2-f0bd0-default-rtdb.asia-southeast1.firebasedatabase.app',
      );
      
      final snapshot = await database.ref(photoRef).get().timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw Exception('Image load timeout'),
      );

      debugPrint('Snapshot exists: ${snapshot.exists}, Value: ${snapshot.value.runtimeType}');
      
      if (snapshot.exists && snapshot.value is Map) {
        final data = snapshot.value as Map;
        final base64String = data['image'] as String?;
        
        debugPrint('Base64 string length: ${base64String?.length ?? 0}');
        
        if (base64String != null && base64String.isNotEmpty) {
          final bytes = base64Decode(base64String);
          debugPrint('Decoded image bytes: ${bytes.length}');
          return Image.memory(bytes, fit: BoxFit.cover);
        }
      }
      
      throw Exception('Invalid image data');
    } catch (e) {
      debugPrint('Error fetching image: $e');
      rethrow;
    }
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() => _isLoading = true);
        _uploadProgress = 0;

        try {
          await _userService.addPhotoWithProgress(
            File(pickedFile.path),
            (progress) {
              setState(() => _uploadProgress = progress);
            },
          );

          debugPrint('Photo upload completed successfully');

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Photo uploaded successfully')),
            );
            // Refresh photos by reloading from Firestore
            _refreshPhotoList();
          }
        } catch (e) {
          debugPrint('Photo upload error: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error uploading photo: $e')),
            );
          }
        } finally {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _uploadProgress = 0;
            });
          }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _removePhoto(String photoUrl) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Photo'),
        content: const Text('Are you sure you want to delete this photo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _userService.removePhoto(photoUrl);
                setState(() => _photoUrls.remove(photoUrl));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Photo deleted')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error deleting photo: $e')),
                  );
                }
              }
            },
            child: const Text('Delete',
                style: TextStyle(color: Color(0xFFE53935))),
          ),
        ],
      ),
    );
  }

  // Refresh photo list from Firestore
  Future<void> _refreshPhotoList() async {
    try {
      final uid = _userService.currentUserUid;
      if (uid == null) return;
      
      debugPrint('Refreshing photo list for user: $uid');
      
      // Wait for database to sync
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Get the current user profile to fetch the updated photos
      final firestoreService = FirestoreService();
      final updatedProfile = await firestoreService.getUserProfile(uid);
      
      debugPrint('Updated profile photos: ${updatedProfile?.photoUrls.length ?? 0}');
      
      if (updatedProfile != null && mounted) {
        setState(() {
          _photoUrls = List.from(updatedProfile.photoUrls);
        });
        debugPrint('Photo URLs updated: $_photoUrls');
      }
    } catch (e) {
      debugPrint('Error refreshing photo list: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Collection'),
        elevation: 0,
        backgroundColor: Theme.of(context).primaryColor,
      ),
      body: _isLoading && _uploadProgress < 1.0
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 100,
                    height: 100,
                    child: CircularProgressIndicator(
                      value: _uploadProgress,
                      strokeWidth: 3,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Uploading: ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ],
              ),
            )
          : _photoUrls.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.image_not_supported_outlined,
                        size: 80,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No photos yet',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[600],
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add your first photo',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.grey[500],
                              fontWeight: FontWeight.w300,
                            ),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _photoUrls.length,
                  itemBuilder: (context, index) {
                    return FutureBuilder<Image>(
                      key: ValueKey(_photoUrls[index]),
                      future: _fetchImageFromDatabase(_photoUrls[index]),
                      builder: (context, snapshot) {
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFD4AF37).withOpacity(0.2),
                                    width: 1,
                                  ),
                                  color: Colors.grey[200],
                                ),
                                child: snapshot.connectionState == ConnectionState.waiting
                                    ? const Center(child: CircularProgressIndicator())
                                    : snapshot.hasError
                                        ? Container(
                                            color: Colors.grey[300],
                                            child: const Icon(Icons.error),
                                          )
                                        : snapshot.hasData
                                            ? snapshot.data!
                                            : Container(
                                                color: Colors.grey[300],
                                                child: const Icon(Icons.image_not_supported),
                                              ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () => _removePhoto(_photoUrls[index]),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFFE53935),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            const Color(0xFFE53935).withOpacity(0.4),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  child: const Icon(
                                    Icons.close,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (context) => Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                color: Theme.of(context).scaffoldBackgroundColor,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.camera_alt_outlined,
                        color: Color(0xFFD4AF37)),
                    title: const Text('Take Photo'),
                    onTap: () {
                      Navigator.pop(context);
                      _pickAndUploadPhoto(ImageSource.camera);
                    },
                  ),
                  ListTile(
                    leading:
                        const Icon(Icons.image_outlined, color: Color(0xFFD4AF37)),
                    title: const Text('Choose from Gallery'),
                    onTap: () {
                      Navigator.pop(context);
                      _pickAndUploadPhoto(ImageSource.gallery);
                    },
                  ),
                ],
              ),
            ),
          );
        },
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        tooltip: 'Add Photo',
        child: const Icon(Icons.add_a_photo),
      ),
    );
  }
}
