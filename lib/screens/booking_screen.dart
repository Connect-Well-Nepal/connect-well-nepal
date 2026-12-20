import 'package:flutter/material.dart';
import '../services/visits.dart';

class Directory extends StatefulWidget {
  final VoidCallback booked;
  const Directory({super.key, required this.booked});
  @override
  State<Directory> createState() => _DirectoryState();
}

class _DirectoryState extends State<Directory> {
  late Future<Data> results = Visits.request('directory');
  String query = '';
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      Text(
        'Find a clinician',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 18),
      TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Name, specialty or hospital',
          border: OutlineInputBorder(),
        ),
        onChanged: (s) => setState(() => query = s.trim().toLowerCase()),
      ),
      const SizedBox(height: 18),
      FutureBuilder<Data>(
        future: results,
        builder: (context, s) {
          if (s.hasError) {
            return Column(
              children: [
                Text(s.error.toString()),
                TextButton(
                  onPressed: () =>
                      setState(() => results = Visits.request('directory')),
                  child: const Text('Retry'),
                ),
              ],
            );
          }
          if (!s.hasData) return const LinearProgressIndicator();
          final doctors = (s.data!['doctors'] as List)
              .cast<Data>()
              .where(
                (d) => [
                  d['name'],
                  d['specialty'],
                  d['hospitalAffiliation'],
                ].join(' ').toLowerCase().contains(query),
              )
              .toList();
          if (doctors.isEmpty) {
            return const Text(
              'No matching clinicians. Try another search or check back later.',
            );
          }
          return Column(
            children: doctors
                .map(
                  (d) => Card(
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_outlined,
                                color: Color(0xff137562),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  d['name'],
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            [
                              d['specialty'],
                              d['qualification'],
                              d['hospitalAffiliation'],
                            ].whereType<String>().join(' · '),
                          ),
                          if (d['bio'] != null) Text(d['bio']),
                          if (d['inPersonLocation'] is Data)
                            const Text('Online chat and in-person visits'),
                          if (d['quick'] == true)
                            const Text(
                              'Accepting short-notice requests',
                              style: TextStyle(color: Color(0xff137562)),
                            ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilledButton(
                                onPressed: () async {
                                  final done = await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BookingScreen(
                                        doctorId: d['id'],
                                        name: d['name'],
                                        clinic: d['inPersonLocation'] as Data?,
                                      ),
                                    ),
                                  );
                                  if (mounted && done == true) widget.booked();
                                },
                                child: const Text('View times'),
                              ),
                              Text(
                                d['consultationFee'] == null
                                    ? 'Fee not listed'
                                    : 'NPR ${d["consultationFee"]}',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          );
        },
      ),
    ],
  );
}

class BookingScreen extends StatefulWidget {
  final String doctorId, name;
  final Data? existing, clinic;
  const BookingScreen({
    super.key,
    required this.doctorId,
    required this.name,
    this.existing,
    this.clinic,
  });
  @override
  State<BookingScreen> createState() => _BookingState();
}

class _BookingState extends State<BookingScreen> {
  late String date = widget.existing?['date'] ?? day(nowMs);
  late String type = widget.existing?['type'] ?? (clinicPreview ? 'chat' : 'video');
  late final notes = TextEditingController(text: widget.existing?['symptoms']);
  int? selected;
  bool busy = false;
  late Future<Data> times = load();
  Future<Data> load() =>
      Visits.request('slots', {'doctorId': widget.doctorId, 'date': date, 'type': type});
  void refresh() => setState(() {
    selected = null;
    times = load();
  });
  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || selected == null) return;
    setState(() => busy = true);
    try {
      await Visits.request(widget.existing == null ? 'book' : 'reschedule', {
        'doctorId': widget.doctorId,
        'date': date,
        'startMs': selected,
        'type': type,
        if (!clinicPreview) 'symptoms': notes.text.trim(),
        if (widget.existing != null) 'appointmentId': widget.existing!['id'],
      });
      if (mounted) Navigator.pop(context, true);
    } on VisitFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
      setState(() => busy = false);
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Text(
                widget.existing == null ? 'Request a visit' : 'Move your visit',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text('30 minutes · Nepal time (UTC+5:45)'),
              if (clinicPreview && widget.existing == null && widget.clinic != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final mode in ['chat', 'in_person'])
                        ChoiceChip(
                          label: Text(mode == 'chat' ? 'Online chat' : 'In-person visit'),
                          selected: type == mode,
                          onSelected: (_) {
                            if (type == mode) return;
                            type = mode;
                            refresh();
                          },
                        ),
                    ],
                  ),
                ),
              if (clinicPreview && widget.clinic == null && type == 'chat')
                const Text('Online chat'),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(date),
                onPressed: () async {
                  final today = DateTime.parse(day(nowMs));
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.parse(date).isBefore(today)
                        ? today
                        : DateTime.parse(date),
                    firstDate: today,
                    lastDate: today.add(const Duration(days: 90)),
                  );
                  if (picked != null && mounted) {
                    date = picked.toIso8601String().substring(0, 10);
                    refresh();
                  }
                },
              ),
              const SizedBox(height: 18),
              FutureBuilder<Data>(
                future: times,
                builder: (context, s) {
                  if (s.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (s.hasError) {
                    return TextButton(
                      onPressed: refresh,
                      child: Text('${s.error} Retry'),
                    );
                  }
                  final free = (s.data!['times'] as List).cast<int>();
                  final quick = (s.data!['quick'] as List?) ?? [];
                  final location = s.data!['inPersonLocation'] as Data?;
                  if (free.isEmpty) {
                    return const Text(
                      'No openings on this date. Choose another day.',
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (location != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text('${location["name"]} · ${location["address"]}'),
                        ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        children: free
                            .map(
                              (t) => ChoiceChip(
                                label: Text(
                                  quick.contains(t)
                                      ? 'Soon · ${clock(t)}'
                                      : clock(t),
                                ),
                                selected: t == selected,
                                onSelected: (_) => setState(() => selected = t),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  );
                },
              ),
              const Divider(height: 40),
              if (!clinicPreview) Wrap(
                spacing: 8,
                children: ['video', 'voice', if (!demoMode) 'chat']
                    .map(
                      (key) => ChoiceChip(
                        label: Text(
                          {
                            'video': 'Video',
                            'voice': 'Audio',
                            'chat': 'Chat',
                          }[key]!,
                        ),
                        selected: key == type,
                        onSelected: (_) => setState(() => type = key),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),
              if (!demoMode && !clinicPreview)
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    maxLength: 1500,
                    decoration: const InputDecoration(
                      labelText: 'Reason for visit (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
              Text(
                widget.existing == null
                    ? 'Your clinician will confirm the time.'
                    : 'Changing the time releases your original slot and requires a new confirmation.',
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: selected == null || busy ? null : submit,
                child: Text(busy ? 'Saving…' : 'Send request'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
