import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_home.dart';
import 'app_theme.dart';
import 'auth_screen.dart';
import 'customer_home.dart';
import 'dineflow_repository.dart';
import 'firebase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final useNativeAndroidConfig =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (!FirebaseConfig.isConfigured && !useNativeAndroidConfig) {
    runApp(const DineFlowApp());
    return;
  }
  try {
    if (FirebaseConfig.isConfigured) {
      await Firebase.initializeApp(options: FirebaseConfig.options);
    } else {
      await Firebase.initializeApp();
    }
    runApp(const DineFlowApp(firebaseInitialized: true));
  } on FirebaseException catch (error) {
    runApp(DineFlowApp(initializationError: error.message ?? error.code));
  }
}

class DineFlowApp extends StatelessWidget {
  const DineFlowApp({
    super.key,
    this.firebaseInitialized = false,
    this.initializationError,
  });

  final bool firebaseInitialized;
  final String? initializationError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DineFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: olive,
          primary: olive,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: ink,
          centerTitle: false,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      home: firebaseInitialized && initializationError == null
          ? const _SplashScreen(nextScreen: AuthGate())
          : _SplashScreen(
              nextScreen: AuthScreen(
                initializationError:
                    initializationError ??
                    (FirebaseConfig.isConfigured
                        ? null
                        : 'Firebase is not configured. Sign-in and registration are unavailable.'),
              ),
            ),
    );
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({required this.nextScreen});

  final Widget nextScreen;

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen> {
  bool _showDestination = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showDestination = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showDestination) return widget.nextScreen;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/dineflow_logo.jpeg',
              width: 240,
              height: 240,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 20),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = DineFlowRepository();
    return StreamBuilder(
      stream: repository.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }
        final user = snapshot.data;
        if (user == null) return const AuthScreen();
        return StreamBuilder<bool>(
          stream: repository.watchAdminAccess(user.uid),
          builder: (context, roleSnapshot) {
            if (roleSnapshot.hasError) {
              return _MessageScreen(
                title: 'Could not verify account access',
                message: '${roleSnapshot.error}',
                action: () => repository.signOut(),
                actionLabel: 'Sign out',
              );
            }
            if (!roleSnapshot.hasData) return const _LoadingScreen();
            return roleSnapshot.data!
                ? AdminHome(repository: repository, user: user)
                : CustomerHome(repository: repository, user: user);
          },
        );
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _MessageScreen extends StatelessWidget {
  const _MessageScreen({
    required this.title,
    required this.message,
    required this.action,
    required this.actionLabel,
  });

  final String title;
  final String message;
  final Future<void> Function() action;
  final String actionLabel;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(onPressed: action, child: Text(actionLabel)),
          ],
        ),
      ),
    ),
  );
}
