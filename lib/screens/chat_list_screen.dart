import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/chat_service.dart';

class ChatArchive extends StatelessWidget {
  final String uid;
  const ChatArchive({super.key, required this.uid});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Earlier conversations')),
    body: StreamBuilder(
      stream: ChatService().getConversations(uid),
      builder: (context, s) {
        if (s.hasError) return const Text('Could not load conversations.');
        if (!s.hasData) return const LinearProgressIndicator();
        if (s.data!.isEmpty) {
          return const Center(child: Text('No earlier conversations.'));
        }
        return ListView(
          children: [
            for (final thread in s.data!)
              ListTile(
                title: Text(thread.getOtherParticipantName(uid)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Archive')),
                      body: StreamBuilder(
                        stream: FirebaseFirestore.instance
                            .collection('messages')
                            .where('conversationId', isEqualTo: thread.id)
                            .orderBy('timestamp', descending: true)
                            .snapshots(),
                        builder: (context, s) {
                          if (s.hasError) {
                            return const Text('Could not load messages.');
                          }
                          return ListView(
                            reverse: true,
                            children: [
                              for (final doc in s.data?.docs ?? [])
                                ListTile(
                                  title: Text(doc['senderName']),
                                  subtitle: Text(doc['content']),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
