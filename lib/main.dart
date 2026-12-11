import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_home.dart';
import 'app_theme.dart';
import 'auth_screen.dart';
import 'customer_home.dart';
import 'dineflow_repository.dart';
import 'firebase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!FirebaseConfig.isConfigured) {
    runApp(const DineFlowApp());
    return;
  }
  try {
    await Firebase.initializeApp(options: FirebaseConfig.options);
    runApp(const DineFlowApp());
  } on FirebaseException catch (error) {
    runApp(DineFlowApp(initializationError: error.message ?? error.code));
  }
}

class DineFlowApp extends StatelessWidget {
  const DineFlowApp({super.key, this.initializationError});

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
      home: initializationError != null
          ? FirebaseSetupScreen(error: initializationError!)
          : FirebaseConfig.isConfigured
          ? const AuthGate()
          : const FirebaseSetupScreen(),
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

class FirebaseSetupScreen extends StatelessWidget {
  const FirebaseSetupScreen({super.key, this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.restaurant_menu, size: 40, color: olive),
                const SizedBox(height: 18),
                Text(
                  error == null
                      ? 'Connect your Firebase project'
                      : 'Firebase setup error',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: ink, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(
                  error ??
                      'Pass your Firebase project values with --dart-define. '
                          'See README.md for setup and Firestore rules.',
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  SelectableText(error!),
                ],
              ],
            ),
          ),
        ),
      ),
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
