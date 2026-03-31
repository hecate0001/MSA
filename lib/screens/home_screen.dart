import 'package:flutter/material.dart';
import 'package:moby/models/user_model.dart';
import 'package:moby/screens/photo_gallery_screen_new.dart';
import 'package:moby/screens/profile_screen_new.dart';
import 'package:moby/screens/video_gallery_screen_new.dart';
import 'package:moby/services/auth_service.dart';
import 'package:moby/services/firestore_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await _authService.signOut();
              if (mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = _authService.currentUser?.uid;
    
    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('No user logged in')),
      );
    }

    return StreamBuilder<UserProfile?>(
      stream: _firestoreService.getUserProfileStream(uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Error: ${snapshot.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _handleLogout,
                    child: const Text('Logout'),
                  ),
                ],
              ),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final userProfile = snapshot.data!;
        final screens = [
          ProfileScreen(
            userProfile: userProfile,
            onLogout: _handleLogout,
          ),
          PhotoGalleryScreen(photoUrls: userProfile.photoUrls),
          VideoGalleryScreen(videoUrls: userProfile.videoUrls),
        ];

        return Scaffold(
          body: screens[_selectedIndex],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: (index) {
              setState(() => _selectedIndex = index);
            },
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.person),
                label: 'Profile',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.image),
                label: 'Photos',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.videocam),
                label: 'Videos',
              ),
            ],
          ),
        );
      },
    );
  }
}
