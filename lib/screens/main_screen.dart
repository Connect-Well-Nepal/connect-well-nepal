import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/local_notification_service.dart';
import '../services/visits.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../providers/app_provider.dart';
import 'appointment_screen.dart';
import 'booking_screen.dart';
import 'category_screen.dart';
import 'resources_screen.dart';
import 'profile_screen.dart';
import 'all_healthcare_screen.dart';
import 'auth_screen.dart';
import 'verification_screen.dart';
import 'doctor_registration_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainState();
}

class _MainState extends State<MainScreen> {
  int index = 0;
  StreamSubscription? reminders;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.watch<AppProvider>().currentUser;
    if (authOnlyPreview ||
        kIsWeb ||
        user == null ||
        user.isGuest ||
        reminders != null ||
        FirebaseAuth.instance.currentUser?.emailVerified != true) {
      return;
    }
    reminders = Visits.appointments
        .where(
          user.isHealthcareProfessional ? 'doctorId' : 'patientId',
          isEqualTo: user.id,
        )
        .snapshots()
        .listen((snapshot) {
          for (final change in snapshot.docChanges) {
            if (change.doc.data()?['status'] != 'confirmed') {
              unawaited(LocalNotificationService().cancel(change.doc.id));
            }
          }
        }, onError: (_) {});
  }

  @override
  void dispose() {
    reminders?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppProvider>().currentUser;
    if (user == null) return const AuthScreen();
    if (!user.isGuest &&
        FirebaseAuth.instance.currentUser?.emailVerified != true) {
      return VerificationScreen(email: user.email, role: user.role);
    }
    final doctor = user.isHealthcareProfessional;
    // Invited preview profiles are read-only. Show the sign-in preview without
    // asking for professional credentials or marking the provider as verified.
    if (!authOnlyPreview &&
        doctor &&
        (user.licenseNumber ?? '').isEmpty &&
        !user.isVerifiedDoctor) {
      return DoctorRegistrationScreen(role: user.role);
    }
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final pages = authOnlyPreview ? <Widget>[
      _PreviewHome(name: context.read<AppProvider>().displayName,
        openLibrary: () => setState(() => index = 1)),
      const ResourcesScreen(),
      const ProfileScreen(),
    ] : <Widget>[
      if (user.isGuest)
        Center(
          child: FilledButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const AuthScreen()),
            ),
            child: const Text('Sign in to book a visit'),
          ),
        )
      else
        AppointmentsScreen(user: user, book: () => setState(() => index = 1)),
      if (!doctor && !user.isGuest)
        Directory(
          booked: () {
            setState(() => index = 0);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Request sent. Check Visits for confirmation.'),
              ),
            );
          },
        ),
      const ResourcesScreen(),
      if (!user.isGuest) const ProfileScreen(),
    ];
    final tabs = authOnlyPreview ? [
      (Icons.home_outlined, 'Home'),
      (Icons.menu_book_outlined, 'Library'),
      (Icons.person_outline, 'Profile'),
    ] : [
      (Icons.calendar_today_outlined, 'Visits'),
      if (!doctor && !user.isGuest)
        (Icons.person_search_outlined, 'Clinicians'),
      (Icons.menu_book_outlined, 'Library'),
      if (!user.isGuest) (Icons.person_outline, 'Profile'),
    ];
    void select(int i) => setState(() => index = i);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (authOnlyPreview) ...[
              Image.asset(
                'assets/logos/logo_icon.png',
                key: const ValueKey('connectwell-logo'),
                width: 32,
                height: 32,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 10),
            ],
            const Flexible(
              child: Text(
                'Connect Well Nepal',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        centerTitle: false,
        actions: [
          if (!authOnlyPreview) IconButton(
            tooltip: 'Nearby facilities',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AllHealthcareScreen(initialPlaces: []),
              ),
            ),
            icon: const Icon(Icons.location_on_outlined),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              extended: true,
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (final t in tabs)
                  NavigationRailDestination(
                    icon: Icon(t.$1),
                    label: Text(t.$2),
                  ),
              ],
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: pages[index],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (final t in tabs)
                  NavigationDestination(icon: Icon(t.$1), label: t.$2),
              ],
            ),
    );
  }
}

class _PreviewHome extends StatelessWidget {
  const _PreviewHome({required this.name, required this.openLibrary});
  final String name;
  final VoidCallback openLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void category(String name) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => CategoryScreen(category: name),
      ));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Text('Welcome, $name', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 6),
        const Text('How can we help you today?'),
        const SizedBox(height: 20),
        Card(
          color: theme.colorScheme.primaryContainer,
          child: ListTile(
            leading: const Icon(Icons.spa_outlined),
            title: const Text('Self-Care Hub'),
            subtitle: const Text('Explore health and wellness resources'),
            trailing: const Icon(Icons.chevron_right),
            onTap: openLibrary,
          ),
        ),
        const SizedBox(height: 20),
        Text('Quick Self-Care', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.self_improvement),
              label: const Text('Meditation'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Mindful breathing'),
                  content: const Text(
                    'Sit comfortably and notice your breathing. Let each breath '
                    'come naturally. If your mind wanders, gently bring your '
                    'attention back to the next breath.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.fitness_center),
              label: const Text('Exercise'),
              onPressed: () => category('Fitness & Exercise'),
            ),
            ActionChip(
              avatar: const Icon(Icons.restaurant_outlined),
              label: const Text('Nutrition'),
              onPressed: () => category('Nutrition'),
            ),
            ActionChip(
              avatar: const Icon(Icons.psychology_outlined),
              label: const Text('Mental Health'),
              onPressed: () => category('Mental Wellness'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Card(
          child: ListTile(
            leading: Icon(Icons.calendar_today_outlined),
            title: Text('Appointments and chat'),
            subtitle: Text('Not available in this test yet.'),
          ),
        ),
      ],
    );
  }
}
