import 'package:flutter/material.dart';

/// An explicitly simulated local visit. It requests no permissions, makes
/// no network requests, and cannot connect to a real clinician.
class CallSampleScreen extends StatefulWidget {
  const CallSampleScreen({super.key});

  @override
  State<CallSampleScreen> createState() => _CallSampleScreenState();
}

class _CallSampleScreenState extends State<CallSampleScreen> {
  bool joined = false;
  bool camera = true;
  bool microphone = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Practice video call')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Card(
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Sample call only'),
                  subtitle: Text(
                    'No real clinician, camera, microphone or recording is connected.',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xff102334),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircleAvatar(
                          radius: 44,
                          child: Icon(Icons.person, size: 48),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          joined ? 'Sample participant' : 'Ready to practice',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          joined
                              ? 'Camera ${camera ? "on" : "off"} · Mic ${microphone ? "on" : "off"}'
                              : 'Try the controls before your first visit.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!joined)
                FilledButton.icon(
                  onPressed: () => setState(() => joined = true),
                  icon: const Icon(Icons.videocam),
                  label: const Text('Start practice call'),
                )
              else
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    IconButton.filled(
                      tooltip: camera
                          ? 'Turn sample camera off'
                          : 'Turn sample camera on',
                      onPressed: () => setState(() => camera = !camera),
                      icon: Icon(camera ? Icons.videocam : Icons.videocam_off),
                    ),
                    IconButton.filled(
                      tooltip: microphone
                          ? 'Mute sample microphone'
                          : 'Unmute sample microphone',
                      onPressed: () => setState(() => microphone = !microphone),
                      icon: Icon(microphone ? Icons.mic : Icons.mic_off),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                      ),
                      onPressed: () => setState(() {
                        joined = false;
                        camera = true;
                        microphone = true;
                      }),
                      icon: const Icon(Icons.call_end),
                      label: const Text('End practice call'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
