import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:moby/services/user_service.dart';
import 'package:moby/services/firestore_service.dart';

class VideoGalleryScreen extends StatefulWidget {
  final List<String> videoUrls;

  const VideoGalleryScreen({
    super.key,
    required this.videoUrls,
  });

  @override
  State<VideoGalleryScreen> createState() => _VideoGalleryScreenState();
}

class _VideoGalleryScreenState extends State<VideoGalleryScreen> {
  final UserService _userService = UserService();
  final ImagePicker _imagePicker = ImagePicker();
  late List<String> _videoUrls;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _videoUrls = List.from(widget.videoUrls);
  }

  Future<void> _pickAndUploadVideo() async {
    try {
      final XFile? pickedFile = await _imagePicker.pickVideo(
        source: ImageSource.gallery,
      );

      if (pickedFile != null) {
        setState(() => _isLoading = true);

        try {
          final fileSize = await File(pickedFile.path).length();
          final fileSizeMB = fileSize / (1024 * 1024);

          if (fileSizeMB > 10) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Video file is too large (max 10MB)'),
              ),
            );
            setState(() => _isLoading = false);
            return;
          }

          debugPrint('Starting video upload');
          await _userService.addVideo(File(pickedFile.path));
          debugPrint('Video uploaded successfully');

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Video uploaded successfully')),
            );
            // Refresh video list instead of popping
            _refreshVideoList();
          }
        } catch (e) {
          debugPrint('Video upload error: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error uploading video: $e')),
            );
          }
        } finally {
          if (mounted) {
            setState(() => _isLoading = false);
          }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _removeVideo(String videoUrl) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Video'),
        content: const Text('Are you sure you want to delete this video?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _userService.removeVideo(videoUrl);
                setState(() => _videoUrls.remove(videoUrl));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Video deleted')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error deleting video: $e')),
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

  // Refresh video list from Firestore
  Future<void> _refreshVideoList() async {
    try {
      final uid = _userService.currentUserUid;
      if (uid == null) return;
      
      debugPrint('Refreshing video list for user: $uid');
      
      // Wait for database to sync
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Get the current user profile to fetch the updated videos
      final firestoreService = FirestoreService();
      final updatedProfile = await firestoreService.getUserProfile(uid);
      
      debugPrint('Updated profile videos: ${updatedProfile?.videoUrls.length ?? 0}');
      
      if (updatedProfile != null && mounted) {
        setState(() {
          _videoUrls = List.from(updatedProfile.videoUrls);
        });
        debugPrint('Video URLs updated: $_videoUrls');
      }
    } catch (e) {
      debugPrint('Error refreshing video list: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Recordings'),
        elevation: 0,
        backgroundColor: Theme.of(context).primaryColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _videoUrls.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.videocam_off_outlined,
                        size: 80,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No videos yet',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[600],
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add your first video',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.grey[500],
                              fontWeight: FontWeight.w300,
                            ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _videoUrls.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      key: ValueKey(_videoUrls[index]),
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 200,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  colors: [
                                    Theme.of(context).primaryColor,
                                    Theme.of(context).primaryColor.withOpacity(0.7),
                                  ],
                                ),
                                border: Border.all(
                                  color: const Color(0xFFD4AF37).withOpacity(0.2),
                                  width: 1,
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Icon(
                                    Icons.play_circle_outline,
                                    size: 80,
                                    color: Colors.white.withOpacity(0.8),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 12,
                            right: 12,
                            child: GestureDetector(
                              onTap: () => _removeVideo(_videoUrls[index]),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFE53935),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFE53935)
                                          .withOpacity(0.4),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(8),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 12,
                            left: 12,
                            right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Video ${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _pickAndUploadVideo,
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        tooltip: 'Add Video',
        child: const Icon(Icons.add_a_photo),
      ),
    );
  }
}
