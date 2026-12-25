import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/visits.dart';

class ChatScreen extends StatefulWidget {
  final String id, name;
  const ChatScreen({super.key, required this.id, required this.name});
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  final input = TextEditingController();
  late final String? uid = FirebaseAuth.instance.currentUser?.uid;
  late final ref = Visits.appointments.doc(widget.id);
  late final status = ref.snapshots();
  late final messages = ref
      .collection('messages')
      .orderBy('sentAt', descending: true)
      .snapshots();
  bool busy = false;
  late Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final senderId = uid;
    if (senderId == null || busy || input.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await ref.collection('messages').add({
        'senderId': senderId,
        'sentAt': FieldValue.serverTimestamp(),
        'body': input.text.trim(),
      });
      if (mounted) input.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Message not sent. Check your visit time and connection.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Expanded(
                child: StreamBuilder(
                  stream: messages,
                  builder: (context, s) {
                    if (s.hasError) {
                      return const Center(child: Text('Chat unavailable.'));
                    }
                    if (!s.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = s.data!.docs;
                    if (docs.isEmpty) {
                      return const Center(child: Text('No messages yet.'));
                    }
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final d = docs[i].data();
                        final mine = d['senderId'] == uid;
                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Card(
                            color: mine
                                ? Theme.of(
                                    context,
                                  ).colorScheme.secondaryContainer
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: SelectableText(
                                (d['body'] ?? '').toString(),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              StreamBuilder(
                stream: status,
                builder: (context, s) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: canJoin(s.data?.data() ?? {}, nowMs)
                      ? Row(
                          children: [
                            Expanded(
                              child: TextField(
                                enabled: !busy,
                                controller: input,
                                maxLength: 2000,
                                decoration: const InputDecoration(
                                  hintText: 'Message',
                                  border: OutlineInputBorder(),
                                ),
                                onSubmitted: (_) => send(),
                              ),
                            ),
                            IconButton(
                              onPressed: busy ? null : send,
                              tooltip: 'Send',
                              icon: const Icon(Icons.send_outlined),
                            ),
                          ],
                        )
                      : const Text('Messages can be sent during the visit.'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
