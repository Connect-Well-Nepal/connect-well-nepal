import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:connect_well_nepal/models/chat_model.dart';

/// ChatService - Handles all chat-related Firebase operations
class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection references
  CollectionReference get _conversationsRef =>
      _firestore.collection('conversations');

  /// Get all conversations for a user (works for both doctors and patients)
  Stream<List<ConversationModel>> getConversations(String userId) {
    try {
      return _conversationsRef
          .where(
            Filter.or(
              Filter('patientId', isEqualTo: userId),
              Filter('doctorId', isEqualTo: userId),
            ),
          )
          .orderBy('lastMessageTime', descending: true)
          .snapshots()
          .map((snapshot) {
            try {
              return snapshot.docs
                  .map((doc) {
                    try {
                      return ConversationModel.fromFirestore(doc);
                    } catch (e) {
                      debugPrint('Error parsing conversation ${doc.id}: $e');
                      return null;
                    }
                  })
                  .whereType<ConversationModel>()
                  .toList();
            } catch (e) {
              debugPrint('Error mapping conversations: $e');
              return <ConversationModel>[];
            }
          });
    } catch (e) {
      debugPrint('Error getting conversations stream: $e');
      return Stream.value(<ConversationModel>[]);
    }
  }
}
