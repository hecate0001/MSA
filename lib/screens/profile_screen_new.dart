import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:moby/models/user_model.dart';
import 'package:moby/screens/edit_profile_screen_new.dart';

class ProfileScreen extends StatelessWidget {
  static const String _databaseUrl =
      'https://mob-app-2-f0bd0-default-rtdb.asia-southeast1.firebasedatabase.app';

  final UserProfile? userProfile;
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.userProfile,
    required this.onLogout,
  });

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

      // Handle profile pictures
      if (normalizedRef.startsWith('profile_pictures/')) {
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
      }
      
      // Handle gallery photos (user_photos/uid/fileName)
      if (normalizedRef.startsWith('user_photos/')) {
        final snapshot = await database.ref(normalizedRef).get().timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Image load timeout'),
        );

        debugPrint('Fetching gallery photo: $normalizedRef, exists: ${snapshot.exists}');
        
        if (snapshot.exists && snapshot.value is Map) {
          final data = snapshot.value as Map;
          final base64String = data['image'] as String?;
          
          if (base64String != null && base64String.isNotEmpty) {
            return base64String;
          }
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

  // Helper function to display images
  Widget _buildProfileImage(String? photoUrl) {
    if (photoUrl == null) {
      return const Icon(Icons.person, size: 70, color: Colors.grey);
    }

    // If it's a database reference, fetch the image  
    final isRealtimeDbRef = photoUrl.startsWith('profile_pictures/') ||
      photoUrl.startsWith('user_photos/') ||
      photoUrl.startsWith('/') ||
      photoUrl.contains('firebasedatabase.app');

    if (isRealtimeDbRef) {
      return FutureBuilder<String?>(
      key: ValueKey(photoUrl),
        future: _fetchImageFromDatabase(photoUrl),
        builder: (context, snapshot) {
          // Handle errors or timeout
          if (snapshot.hasError) {
            debugPrint('Image fetch error: ${snapshot.error}');
            return const Icon(Icons.person, size: 70, color: Colors.grey);
          }

          // Still loading - show spinner with a reasonable timeout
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

          // No data or empty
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

    // Regular network URL with caching
    return CachedNetworkImage(
      imageUrl: photoUrl,
      fit: BoxFit.cover,
      placeholder: (context, url) => const CircularProgressIndicator(),
      errorWidget: (context, url, error) =>
          const Icon(Icons.person, size: 70, color: Colors.grey),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (userProfile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        elevation: 0,
        backgroundColor: Theme.of(context).primaryColor,
        actions: [
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: const [
                    Icon(Icons.logout_outlined),
                    SizedBox(width: 10),
                    Text('Sign Out'),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'logout') {
                onLogout();
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Profile Header with gradient
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).primaryColor,
                    Theme.of(context).primaryColor.withOpacity(0.7),
                  ],
                ),
              ),
              child: Column(
                children: [
                  // Profile Picture with elegant border
                  Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFFD4AF37),
                        width: 4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD4AF37).withOpacity(0.3),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: userProfile!.photoUrl != null
                        ? ClipOval(
                            child: _buildProfileImage(userProfile!.photoUrl),
                          )
                        : const Icon(Icons.person,
                            size: 70, color: Colors.grey),
                  ),
                  const SizedBox(height: 20),

                  // Display Name
                  Text(
                    userProfile!.displayName ?? 'Profile User',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                  ),

                  // Email
                  const SizedBox(height: 4),
                  Text(
                    userProfile!.email,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withOpacity(0.8),
                          fontWeight: FontWeight.w300,
                        ),
                  ),

                  // Bio
                  if (userProfile!.bio != null && userProfile!.bio!.isNotEmpty)
                    Column(
                      children: [
                        const SizedBox(height: 12),
                        Text(
                          userProfile!.bio!,
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withOpacity(0.7),
                                    fontWeight: FontWeight.w300,
                                  ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Edit Profile Button
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (context) => SingleChildScrollView(
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.of(context).viewInsets.bottom,
                          ),
                          child: EditProfileScreen(userProfile: userProfile!),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Profile'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),

            // Stats Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatCard(
                    label: 'Photos',
                    count: userProfile!.photoUrls.length,
                  ),
                  Container(
                    width: 1,
                    height: 40,
                    color: Colors.grey[300],
                  ),
                  _StatCard(
                    label: 'Videos',
                    count: userProfile!.videoUrls.length,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Photos Section
            if (userProfile!.photoUrls.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Photos',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                  ),
                ),
              ),
              SizedBox(
                height: 150,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: userProfile!.photoUrls.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 150,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFD4AF37).withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: FutureBuilder<String?>(
                            key: ValueKey(userProfile!.photoUrls[index]),
                            future: _fetchImageFromDatabase(userProfile!.photoUrls[index]),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState == ConnectionState.waiting) {
                                return const Center(child: CircularProgressIndicator());
                              }
                              
                              if (snapshot.hasError) {
                                return Container(
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.error),
                                );
                              }
                              
                              if (snapshot.hasData && snapshot.data != null && snapshot.data!.isNotEmpty) {
                                try {
                                  final bytes = base64Decode(snapshot.data!);
                                  return Image.memory(bytes, fit: BoxFit.cover);
                                } catch (e) {
                                  debugPrint('Error decoding image: $e');
                                  return Container(
                                    color: Colors.grey[300],
                                    child: const Icon(Icons.error),
                                  );
                                }
                              }
                              
                              return Container(
                                color: Colors.grey[300],
                                child: const Icon(Icons.image_not_supported),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Videos Section
            if (userProfile!.videoUrls.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Videos',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                  ),
                ),
              ),
              SizedBox(
                height: 150,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: userProfile!.videoUrls.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 150,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: Colors.grey[200],
                            border: Border.all(
                              color: const Color(0xFFD4AF37).withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(Icons.play_circle_outline,
                                  size: 50,
                                  color: Theme.of(context).primaryColor),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int count;

  const _StatCard({
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: Theme.of(context).primaryColor,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}
