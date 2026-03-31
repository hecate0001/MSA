import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen_new.dart';
import 'services/firestore_service.dart';
import 'services/user_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Initialize Firebase Realtime Database with correct region
  FirebaseDatabase.instance
      .refFromURL('https://mob-app-2-f0bd0-default-rtdb.asia-southeast1.firebasedatabase.app');
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Linkly - Refined Connections',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme(
          brightness: Brightness.light,
          primary: const Color(0xFF2C1B47), // Deep luxury purple
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFF3D2E5C),
          onPrimaryContainer: Colors.white,
          secondary: const Color(0xFFD4AF37), // Gold accent
          onSecondary: const Color(0xFF2C1B47),
          secondaryContainer: const Color(0xFFFAF3E0),
          onSecondaryContainer: const Color(0xFF2C1B47),
          tertiary: const Color(0xFF888888),
          onTertiary: Colors.white,
          error: const Color(0xFFB3261E),
          onError: Colors.white,
          surface: Colors.white,
          onSurface: const Color(0xFF1C1B1B),
          outline: const Color(0xFFD4D4D4),
        ),
        typography: Typography.material2021(),
      ),
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final FirestoreService _firestoreService = FirestoreService();
  final UserService _userService = UserService();

  Future<void> _initializeUserProfile(User user) async {
    try {
      final existingProfile = await _firestoreService.getUserProfile(user.uid);
      if (existingProfile == null) {
        // Create initial profile for new users (fire-and-forget)
        _userService.createInitialUserProfile(user.uid, user.email ?? '')
            .catchError((e) => debugPrint('Error creating profile: $e'));
      }
    } catch (e) {
      debugPrint('Error initializing user profile: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData && snapshot.data != null) {
          // Initialize profile in background (don't block UI)
          _initializeUserProfile(snapshot.data!);
          // Go directly to HomeScreen - let it handle loading state
          return const HomeScreen();
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text('Error: ${snapshot.error}'),
            ),
          );
        }

        // User is not logged in
        return LoginScreen();
      },
    );
  }
}
