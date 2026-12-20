import 'dart:async';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/visits.dart';

class VideoCallScreen extends StatefulWidget {
  final Data visit;
  final String name;
  const VideoCallScreen({super.key, required this.visit, required this.name});
  @override
  State<VideoCallScreen> createState() => _CallState();
}

class _CallState extends State<VideoCallScreen> with WidgetsBindingObserver {
  RtcEngine? engine;
  StreamSubscription? changes;
  Timer? end, renew, timeout;
  bool get video => widget.visit['type'] == 'video';
  bool ready = false,
      joining = false,
      joined = false,
      muted = false,
      hidden = false,
      remoteHidden = false,
      reconnecting = false,
      closed = false;
  String? error;
  int? peer;
  String channel = '';
  Future<Data> ticket() =>
      Visits.request('ticket', {'appointmentId': widget.visit['id']});
  void redraw(VoidCallback fn) {
    if (mounted && !closed) setState(fn);
  }

  @override
  void initState() {
    super.initState();
    if (demoMode) {
      ready = true;
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    changes = Visits.appointments.doc(widget.visit['id']).snapshots().listen((
      doc,
    ) {
      final current = doc.data();
      if (current?['status'] != 'confirmed' ||
          current?['room'] != widget.visit['room']) {
        stop('This visit has changed or ended.');
      }
    }, onError: (_) => stop('Cannot verify this visit.'));
    prepare();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!kIsWeb && state == AppLifecycleState.paused) {
      stop('Call paused for privacy. Return to your visits to rejoin.');
    }
  }

  void schedule(Data grant) {
    end?.cancel();
    end = Timer(
      Duration(seconds: grant['remaining']),
      () => stop('Your visit has ended.'),
    );
    renew?.cancel();
    if (grant['remaining'] > grant['ttl']) {
      renew = Timer(Duration(seconds: grant['ttl'] - 60), () async {
        try {
          final next = await ticket();
          if (closed) return;
          if (next['channel'] != channel) {
            stop('Your visit has changed.');
            return;
          }
          await engine!.renewToken(next['token']);
          if (!closed) schedule(next);
        } catch (_) {
          stop('Could not renew the call. Please rejoin.');
        }
      });
    }
  }

  Future<void> prepare() async {
    try {
      final grant = await ticket();
      if (closed) return;
      if (!kIsWeb) {
        final permissions = await [
          Permission.microphone,
          if (video) Permission.camera,
        ].request();
        if (permissions.values.any((v) => !v.isGranted)) {
          stop(
            'Allow microphone${video ? " and camera" : ""} access in Settings, then rejoin.',
          );
          return;
        }
      }
      if (closed) return;
      final rtc = createAgoraRtcEngine();
      await rtc.initialize(
        RtcEngineContext(
          appId: grant['appId'],
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ),
      );
      if (closed) {
        await rtc.release();
        return;
      }
      engine = rtc;
      rtc.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (_, elapsed) {
            timeout?.cancel();
            redraw(() {
              joining = false;
              joined = true;
            });
          },
          onUserJoined: (_, uid, elapsed) => redraw(() {
            peer = uid;
            remoteHidden = false;
          }),
          onUserOffline: (_, uid, reason) => redraw(() {
            if (peer == uid) peer = null;
          }),
          onUserMuteVideo: (_, uid, mute) => redraw(() {
            if (peer == uid) remoteHidden = mute;
          }),
          onPermissionError: (_) => stop(
            'Camera or microphone permission denied. Check device settings.',
          ),
          onConnectionStateChanged: (_, state, reason) {
            if (state == ConnectionStateType.connectionStateFailed) {
              stop('Connection failed. Please rejoin.');
              return;
            }
            redraw(
              () => reconnecting =
                  state == ConnectionStateType.connectionStateReconnecting,
            );
          },
          onError: (_, message) => stop(
            'Call failed. Check device permissions and your connection.',
          ),
        ),
      );
      await rtc.enableAudio();
      if (video && !closed) {
        await rtc.enableVideo();
        if (!closed) await rtc.startPreview();
      }
      if (closed) return;
      end = Timer(
        Duration(seconds: grant['remaining']),
        () => stop('Your visit has ended.'),
      );
      redraw(() => ready = true);
    } on VisitFailure catch (e) {
      stop(e.message);
    } catch (_) {
      stop(
        'Cannot start media. Check device permissions and close other camera apps.',
      );
    }
  }

  Future<void> join() async {
    if (demoMode) {
      redraw(() => joined = true);
      return;
    }
    if (joining || joined || closed) return;
    redraw(() => joining = true);
    try {
      final grant = await ticket();
      if (closed) return;
      channel = grant['channel'];
      schedule(grant);
      timeout = Timer(
        const Duration(seconds: 25),
        () => stop('Connection timed out. Please rejoin.'),
      );
      await engine!.joinChannel(
        token: grant['token'],
        channelId: channel,
        uid: grant['uid'],
        options: ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          publishCameraTrack: video,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: video,
        ),
      );
    } catch (_) {
      stop('Could not join. Check your microphone and connection.');
    }
  }

  Future<void> control(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Media control unavailable.')),
        );
      }
    }
  }

  Future<void> cleanup(RtcEngine rtc) async {
    if (video) {
      try {
        await rtc.stopPreview();
      } catch (_) {}
    }
    try {
      await rtc.leaveChannel();
    } catch (_) {}
    try {
      await rtc.release();
    } catch (_) {}
  }

  void stop(String? message) {
    if (closed) return;
    closed = true;
    changes?.cancel();
    end?.cancel();
    timeout?.cancel();
    renew?.cancel();
    final rtc = engine;
    if (rtc != null) unawaited(cleanup(rtc));
    if (message != null && mounted) setState(() => error = message);
  }

  @override
  void dispose() {
    if (!demoMode) {
      WidgetsBinding.instance.removeObserver(this);
      stop(null);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtc = engine;
    final local = rtc != null && video && ready && !hidden && !closed
        ? AgoraVideoView(
            controller: VideoViewController(
              rtcEngine: rtc,
              canvas: const VideoCanvas(uid: 0),
            ),
          )
        : null;
    return Scaffold(
      backgroundColor: const Color(0xff102334),
      appBar: AppBar(title: Text(widget.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (joined &&
                      video &&
                      peer != null &&
                      !remoteHidden &&
                      !closed)
                    AgoraVideoView(
                      controller: VideoViewController.remote(
                        rtcEngine: rtc!,
                        canvas: VideoCanvas(uid: peer!),
                        connection: RtcConnection(channelId: channel),
                      ),
                    )
                  else if (!joined && local != null)
                    local
                  else
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          demoMode
                              ? (joined
                                    ? 'Simulated visit · No media is shared'
                                    : 'Demo preview · No camera or microphone access')
                              : error ??
                                    (!ready
                                        ? 'Preparing devices…'
                                        : joining
                                        ? 'Connecting…'
                                        : !joined
                                        ? 'Audio visit · Your microphone is not shared yet.'
                                        : peer == null
                                        ? 'Waiting for ${widget.name}…'
                                        : video
                                        ? 'Camera off'
                                        : 'Connected to ${widget.name}'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                          ),
                        ),
                      ),
                    ),
                  if (joined && local != null)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      width: 110,
                      height: 148,
                      child: local,
                    ),
                  if (reconnecting && !closed)
                    const Align(
                      alignment: Alignment.topCenter,
                      child: Text(
                        'Reconnecting…',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            if (ready && !joined && video && !closed)
              const Text(
                'Private preview',
                style: TextStyle(color: Colors.white),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  if (ready && !joined && !closed)
                    FilledButton(
                      onPressed: joining ? null : join,
                      child: Text(joining ? 'Connecting…' : 'Join now'),
                    ),
                  if (joined && !closed)
                    IconButton.filled(
                      tooltip: muted ? 'Unmute' : 'Mute',
                      icon: Icon(muted ? Icons.mic_off : Icons.mic),
                      onPressed: () => control(() async {
                        if (!demoMode) await rtc!.muteLocalAudioStream(!muted);
                        redraw(() => muted = !muted);
                      }),
                    ),
                  if (joined && video && !closed)
                    IconButton.filled(
                      tooltip: hidden ? 'Start camera' : 'Stop camera',
                      icon: Icon(hidden ? Icons.videocam_off : Icons.videocam),
                      onPressed: () => control(() async {
                        if (!demoMode) await rtc!.enableLocalVideo(hidden);
                        redraw(() => hidden = !hidden);
                      }),
                    ),
                  if (!demoMode &&
                      ready &&
                      video &&
                      !kIsWeb &&
                      !closed &&
                      !hidden)
                    IconButton.filled(
                      tooltip: 'Switch camera',
                      icon: const Icon(Icons.cameraswitch_outlined),
                      onPressed: () => control(rtc!.switchCamera),
                    ),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                    ),
                    tooltip: 'Leave',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.call_end),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
