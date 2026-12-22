import 'package:flutter/material.dart';

import '../utils/colors.dart';
import 'category_screen.dart';
import 'call_sample_screen.dart';

class ClinicHomeScreen extends StatelessWidget {
  const ClinicHomeScreen({
    super.key,
    required this.name,
    required this.initials,
    required this.openProfile,
    required this.openResources,
    this.openDirectory,
    this.showCallSample = false,
  });

  final String name;
  final String initials;
  final VoidCallback openProfile;
  final VoidCallback openResources;
  final VoidCallback? openDirectory;
  final bool showCallSample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hour = TimeOfDay.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    const shortcuts = [
      ('Meditation', Icons.self_improvement, Colors.purple, ''),
      ('Exercise', Icons.fitness_center, Colors.orange, 'Fitness & Exercise'),
      ('Nutrition', Icons.restaurant, Colors.green, 'Nutrition'),
      ('Mental Health', Icons.psychology, Colors.blue, 'Mental Wellness'),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$greeting,', style: theme.textTheme.titleLarge),
                  Text(
                    name,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text('How can we help you today?'),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: 'Open profile',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: openProfile,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppColors.primaryNavyBlue, Colors.redAccent],
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor: theme.colorScheme.surface,
                    foregroundColor: theme.colorScheme.primary,
                    child: ExcludeSemantics(
                      child: Text(initials, style: theme.textTheme.titleLarge),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Material(
          color: Colors.purple.shade800,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple.shade700, Colors.purple.shade900],
              ),
            ),
            child: InkWell(
              onTap: openResources,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.spa, color: Colors.white, size: 32),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Self-Care Hub',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Meditation, exercise, nutrition & more',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('Quick Self-Care', style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = constraints.maxWidth >= 306 && scale <= 1.25
                ? 4
                : 2;
            final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final shortcut in shortcuts)
                  SizedBox(
                    width: width,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => shortcut.$4.isEmpty
                            ? _breathing(context)
                            : Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CategoryScreen(category: shortcut.$4),
                                ),
                              ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 3,
                          ),
                          child: Column(
                            children: [
                              CircleAvatar(
                                backgroundColor: shortcut.$3.withValues(
                                  alpha: .15,
                                ),
                                foregroundColor: theme.colorScheme.onSurface,
                                child: Icon(shortcut.$2),
                              ),
                              const SizedBox(height: 8),
                              Text(shortcut.$1, textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Text('Find a clinician', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.medical_services_outlined),
            title: Text(
              openDirectory == null
                  ? 'Booking is not available in this test'
                  : 'Browse clinicians',
            ),
            trailing: openDirectory == null
                ? null
                : const Icon(Icons.chevron_right),
            onTap: openDirectory,
          ),
        ),
        if (showCallSample) ...[
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Practice video call'),
              subtitle: const Text(
                'Local sample. No real clinician or media connection.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CallSampleScreen(),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _breathing(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mindful breathing'),
        content: const Text(
          'Sit comfortably and notice your breathing. Let each breath '
          'come naturally. If your mind wanders, gently bring your '
          'attention back to the next breath.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}
