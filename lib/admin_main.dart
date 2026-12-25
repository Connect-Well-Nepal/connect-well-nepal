import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:connect_well_nepal/main.dart' show ConnectWellNepalApp;
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/screens/admin_home_screen.dart';
import 'package:connect_well_nepal/services/firebase_config.dart';
import 'package:connect_well_nepal/services/visits.dart';

/// Separate entrypoint for the Connect Well Nepal **Admin Console** application.
///
/// Build or run independently from the Patient & Healthcare app (`lib/main.dart`):
/// - Web:     `flutter build web -t lib/admin_main.dart ...`
/// - Android: `flutter build apk -t lib/admin_main.dart ...`
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final options = DefaultFirebaseOptions.currentPlatform;
    if (authOnlyPreview) {
      if (options.projectId != 'connect-well-nepal-staging') {
        throw StateError('The sign-in preview requires the staging project.');
      }
    } else if (clinicPreview) {
      final uri = Uri.parse(Visits.endpoint);
      if (options.projectId == 'connect-well-nepal' ||
          options.projectId == 'demo-connect-well' ||
          uri.scheme != 'https' ||
          uri.path != '/v1/clinic') {
        throw StateError('The clinic preview requires isolated test settings.');
      }
    }
    await Firebase.initializeApp(options: options);
    const local = bool.fromEnvironment('LOCAL_CLINIC');
    if (local) {
      if (Firebase.app().options.projectId != 'demo-connect-well' ||
          !Visits.endpoint.startsWith('http://127.0.0.1:')) {
        throw StateError(
          'Emulator requires the local test project and endpoint.',
        );
      }
      await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8188);
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Admin app Firebase initialization failed: $e');
    }
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Connect Well Nepal Admin Console needs Firebase configuration.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }

  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppProvider())],
      child: const ConnectWellAdminApp(),
    ),
  );
}

class ConnectWellAdminApp extends StatelessWidget {
  const ConnectWellAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, appProvider, _) {
        return MaterialApp(
          title: 'Connect Well Nepal · Admin',
          debugShowCheckedModeBanner: false,
          builder: clinicPreview
              ? (_, child) => Banner(
                  message: authOnlyPreview ? 'Admin · Staging' : 'Admin Preview',
                  location: BannerLocation.topEnd,
                  child: child ?? const SizedBox.shrink(),
                )
              : null,
          themeMode: appProvider.themeMode,
          theme: ConnectWellNepalApp.buildLightTheme(),
          darkTheme: ConnectWellNepalApp.buildDarkTheme(),
          home: const AdminGate(),
        );
      },
    );
  }
}
