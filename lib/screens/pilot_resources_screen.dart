import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'pilot_intake_screen.dart';

const earlyAccessForm =
    'https://docs.google.com/forms/d/e/1FAIpQLSfVAaQEv-VuqOHWWLX9JZP2TX74gSI2PKygXtVRUw-bQNWANw/viewform';

Future<void> openPilotLink(BuildContext context, String url) async {
  try {
    if (await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.platformDefault,
      webOnlyWindowName: '_blank',
    )) {
      return;
    }
  } catch (_) {
    // Report the failed launch below instead of silently discarding the tap.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Could not open the link. Please try again.')),
  );
}

class PilotResourcesScreen extends StatelessWidget {
  const PilotResourcesScreen({super.key, required this.openPractice});

  final VoidCallback openPractice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Early access', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                Text(
                  'Resources for your next visit',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Use the visit checklist or browse trusted health resources. '
                  'No account is needed. Real appointments and calls are not available yet.',
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => bookingApi.isEmpty
                      ? openPilotLink(context, earlyAccessForm)
                      : Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => const PilotIntake(booking: false),
                          ),
                        ),
                  child: const Text('Join early access'),
                ),
                if (bookingApi.isNotEmpty)
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const PilotIntake(booking: true),
                      ),
                    ),
                    child: const Text('Request a test visit'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const VisitChecklist(),
        const SizedBox(height: 24),
        Text('Health resources', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text('These links open outside the app.'),
        const SizedBox(height: 8),
        const _Resource(
          title: 'WHO Nepal',
          subtitle: 'Public health information and updates',
          url: 'https://www.who.int/nepal',
        ),
        const _Resource(
          title: 'Nepal Ministry of Health and Population',
          subtitle: 'Official public health information and notices',
          url: 'https://mohp.gov.np/',
        ),
        const _Resource(
          title: 'UNICEF Nepal',
          subtitle: 'Maternal and child health resources',
          url: 'https://www.unicef.org/nepal/health',
        ),
        const SizedBox(height: 20),
        Card(
          child: ListTile(
            leading: const Icon(Icons.video_camera_front_outlined),
            title: const Text('Practice booking a visit'),
            subtitle: const Text('Fictional appointments and simulated calls'),
            trailing: const Icon(Icons.chevron_right),
            onTap: openPractice,
          ),
        ),
      ],
    );
  }
}

class _Resource extends StatelessWidget {
  const _Resource({
    required this.title,
    required this.subtitle,
    required this.url,
  });
  final String title;
  final String subtitle;
  final String url;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.menu_book_outlined),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.open_in_new),
      onTap: () => openPilotLink(context, url),
    ),
  );
}

class VisitChecklist extends StatefulWidget {
  const VisitChecklist({super.key});

  @override
  State<VisitChecklist> createState() => _VisitChecklistState();
}

class _VisitChecklistState extends State<VisitChecklist> {
  static const _items = <String, String>{
    'time': 'Confirm the time and time zone with your clinic',
    'device': 'Charge your device and check your internet',
    'quiet': 'Find a quiet, private place',
    'questions': 'Have your questions ready for the clinician',
  };
  static const _key = 'pilot-checklist.v1';
  SharedPreferences? _preferences;
  Set<String> _completed = {};
  bool _busy = true;
  bool _storageAvailable = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      _preferences = preferences;
      final saved = (preferences.getStringList(_key) ?? [])
          .where(_items.containsKey)
          .toSet();
      if (mounted) {
        setState(() {
          _completed = saved;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _storageAvailable = false;
          _busy = false;
        });
      }
    }
  }

  Future<void> _change(Set<String> next) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _completed = next;
    });
    try {
      if (_storageAvailable) {
        final saved = await _preferences?.setStringList(_key, next.toList());
        if (saved != true) throw StateError('Checklist storage unavailable');
      }
    } catch (_) {
      if (mounted) setState(() => _storageAvailable = false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: const Text('Visit checklist'),
            subtitle: Text(
              _storageAvailable
                  ? '${_completed.length} of ${_items.length} ready · Saved on this device'
                  : '${_completed.length} of ${_items.length} ready · Not saved across visits',
            ),
            trailing: TextButton(
              onPressed: _busy || _completed.isEmpty ? null : () => _change({}),
              child: const Text('Reset'),
            ),
          ),
          for (final item in _items.entries)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(item.value),
              value: _completed.contains(item.key),
              onChanged: _busy
                  ? null
                  : (checked) {
                      final next = {..._completed};
                      if (checked == true) {
                        next.add(item.key);
                      } else {
                        next.remove(item.key);
                      }
                      _change(next);
                    },
            ),
        ],
      ),
    ),
  );
}
