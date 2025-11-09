import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// 1. CONSOLIDATED HELPER FUNCTION
String getRedirectUrl() {
  if (kIsWeb) {
    // 🌐 WEB: Standard URL for local development
    return 'http://localhost:3000';
  } else {
    // 📱 MOBILE (Android/iOS): Custom scheme/Deep Link
    // package name should match your app's package identifier here packagename=io.supabase.authdemo 
    return 'io.supabase.authdemo://login-callback/';
  }
}

void main() async {
  // Ensure you replace ANONKEY with your actual key
  await Supabase.initialize(
    url: 'SUPABASEURL',
    anonKey:
        'ANONKEY',
  );
  runApp(const MainApp());
}

final supabase = Supabase.instance.client;

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: HomePage());
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _userId;
  String? _userName;

  @override
  void initState() {
    super.initState();
    supabase.auth.onAuthStateChange.listen((data) {
      setState(() {
        _userId = data.session?.user.id;

        // 2. Safely get the display name from the User object
        // The display name is typically stored in user_metadata after an OAuth sign-in (like Google).
        final user = data.session?.user;

        // Check if the user object exists and has user_metadata
        if (user != null && user.userMetadata != null) {
          // Access the 'name' key, which Google usually provides
          _userName = user.userMetadata!['name'] as String?;
        } else {
          _userName = null;
        }
      });
    });
  }

  // 2. PLATFORM-AWARE SIGN-IN LOGIC
  Future<void> _signInWithGoogle() async {
    // Check if it's a mobile platform AND not running in a web browser
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      // 📱 MOBILE: Use the native ID Token flow
      await _nativeGoogleSignIn();
    }
    // Check if it's the web platform
    else if (kIsWeb) {
      // 🌐 WEB: Use the standard OAuth browser flow with the correct Web redirect URL
      await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo:
            getRedirectUrl(), // Now correctly calls the consolidated function
      );
    } else {
      // Handle other/unsupported platforms
      print('Google Sign-in not configured for this platform.');
    }
  }

  Future<void> _nativeGoogleSignIn() async {
    // IMPORTANT: Replace with your actual Google client IDs
    const webClientId =
        '812262169803-jbq8t32bm0t0bb4k6naf1vesonbmn24v.apps.googleusercontent.com';
    const iosClientId =
        '812262169803-u37sh6qlte80ps4cvucvl0ponrjalk2e.apps.googleusercontent.com';

    final scopes = ['email', 'profile'];
    final googleSignIn = GoogleSignIn.instance;
    await googleSignIn.initialize(
      serverClientId: webClientId,
      clientId: iosClientId,
    );

    final googleUser = await googleSignIn.attemptLightweightAuthentication();

    if (googleUser == null) {
      throw const AuthException('Failed to sign in with Google.');
    }

    final authorization =
        await googleUser.authorizationClient.authorizationForScopes(scopes) ??
        await googleUser.authorizationClient.authorizeScopes(scopes);

    final idToken = googleUser.authentication.idToken;

    if (idToken == null) {
      throw const AuthException('No ID Token found.');
    }

    await supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: authorization.accessToken,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home Page')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Welcome to the Home Page!'),
            Text('Welcome, ${_userName ?? "Guest"}!'),
            Text(_userId ?? "Not signed in"),
            ElevatedButton(
              // 3. CORRECTED BUTTON HANDLER
              onPressed: _signInWithGoogle,
              child: const Text("Sign in with Google"),
            ),
          ],
        ),
      ),
    );
  }
}
