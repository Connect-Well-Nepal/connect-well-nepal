import 'services/visits.dart';
import 'screens/demo_home.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import "package:firebase_auth/firebase_auth.dart";
import "package:cloud_firestore/cloud_firestore.dart";
import 'package:firebase_core/firebase_core.dart';
import 'package:connect_well_nepal/services/firebase_config.dart';
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/screens/splash_screen.dart';
import 'package:connect_well_nepal/utils/colors.dart';
import 'package:flutter/foundation.dart';
import 'package:connect_well_nepal/services/local_notification_service.dart';
import 'package:timezone/data/latest_all.dart' as tz;

/// Entry point of the Connect Well Nepal application
///
/// This file initializes the app:
/// - Firebase initialization (optional)
/// - Provider for state management
/// - Material Design 3 theming with dark mode support
/// - Custom color scheme
/// - Global app configuration
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (demoMode) {
    runApp(const ConnectWellNepalApp());
    return;
  }

  // Initialize timezone data for notifications
  tz.initializeTimeZones();

  // Initialize Firebase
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
    if (kDebugMode) {
      debugPrint('✅ Firebase initialized successfully');
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('❌ Firebase initialization failed: $e');
    }
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Connect Well Nepal needs Firebase configuration. Contact the clinic.',
            ),
          ),
        ),
      ),
    );
    return;
  }

  // Initialize local notifications
  if (!kIsWeb) {
    try {
      await LocalNotificationService().initialize();
      if (kDebugMode) {
        debugPrint('✅ Local notifications initialized successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ Local notifications initialization failed: $e');
      }
    }
  }
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppProvider())],
      child: const ConnectWellNepalApp(),
    ),
  );
}

/// Root widget of the application
class ConnectWellNepalApp extends StatelessWidget {
  const ConnectWellNepalApp({super.key});

  @override
  Widget build(BuildContext context) {
    if (demoMode) {
      return MaterialApp(
        title: 'ConnectWell Nepal | Early Access',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        home: const DemoHome(),
      );
    }
    return Consumer<AppProvider>(
      builder: (context, appProvider, child) {
        return MaterialApp(
          // metadata
          title: 'Connect Well Nepal',
          debugShowCheckedModeBanner: false,

          builder: clinicPreview
              ? (_, child) => Banner(
                  message: authOnlyPreview ? 'Sign-in test only' : 'Private preview',
                  location: BannerLocation.topEnd,
                  child: child ?? const SizedBox.shrink(),
                )
              : null,

          // Theme mode from provider
          themeMode: appProvider.themeMode,

          // Light Theme configuration using Material 3
          theme: buildLightTheme(),

          // Dark Theme configuration
          darkTheme: buildDarkTheme(),

          // Set SplashScreen as the home screen (will navigate to AuthScreen or MainScreen)
          home: const SplashScreen(),
        );
      },
    );
  }

  /// Build light theme
  static ThemeData buildLightTheme() {
    return ThemeData(
      // Enable Material Design 3
      useMaterial3: true,
      fontFamily: 'Google Sans',

      brightness: Brightness.light,

      // Color scheme based on AppColors
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryNavyBlue,
        primary: AppColors.primaryNavyBlue,
        secondary: AppColors.secondaryCrimsonRed,
        surface: AppColors.backgroundWhite,
        surfaceContainer: AppColors.backgroundOffWhite,
        brightness: Brightness.light,
      ),

      // AppBar theme
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: AppColors.primaryNavyBlue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      // Card theme
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: AppColors.backgroundWhite,
      ),

      // Input decoration theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.backgroundOffWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.dividerGray),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: AppColors.primaryNavyBlue,
            width: 2,
          ),
        ),
      ),

      // Elevated button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.secondaryCrimsonRed,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),

      // Text theme
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        bodyMedium: TextStyle(fontSize: 14, color: AppColors.textSecondary),
      ),

      // Scaffold background
      scaffoldBackgroundColor: AppColors.backgroundOffWhite,

      // Bottom navigation bar theme
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primaryNavyBlue,
        unselectedItemColor: AppColors.textSecondary,
      ),
    );
  }

  /// Build dark theme
  static ThemeData buildDarkTheme() {
    const darkBackground = Color(0xFF0D1B2A);
    const darkSurface = Color(0xFF1B263B);
    const darkCard = Color(0xFF1E2A3A);

    return ThemeData(
      // Enable Material Design 3
      useMaterial3: true,
      fontFamily: 'Google Sans',

      brightness: Brightness.dark,

      // Color scheme for dark mode
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryNavyBlue,
        primary: const Color(0xFF5A7BC0),
        secondary: AppColors.secondaryCrimsonRed,
        surface: darkSurface,
        surfaceContainer: darkCard,
        brightness: Brightness.dark,
      ),

      // AppBar theme
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: darkSurface,
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      // Card theme
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: darkCard,
      ),

      // Input decoration theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: AppColors.secondaryCrimsonRed,
            width: 2,
          ),
        ),
      ),

      // Elevated button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.secondaryCrimsonRed,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),

      // Text theme
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: Colors.white),
        bodyMedium: TextStyle(fontSize: 14, color: Colors.white70),
      ),

      // Scaffold background
      scaffoldBackgroundColor: darkBackground,

      // Bottom navigation bar theme
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: darkSurface,
        selectedItemColor: const Color(0xFF5A7BC0),
        unselectedItemColor: Colors.white54,
      ),
    );
  }
}
