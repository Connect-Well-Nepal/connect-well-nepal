import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/utils/colors.dart';

/// ConnectWell Sathi - Honest local navigation guide (non-diagnostic)
class AIAssistantScreen extends StatefulWidget {
  const AIAssistantScreen({super.key});

  @override
  State<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _AIAssistantScreenState extends State<AIAssistantScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _addWelcomeMessage();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  AppProvider? _maybeProvider(BuildContext context, {bool listen = false}) {
    try {
      return Provider.of<AppProvider>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  void _addWelcomeMessage() {
    final appProvider = _maybeProvider(context);
    final userName = appProvider?.currentUser?.firstName ?? 'there';
    final isDoctor =
        (appProvider?.isDoctor ?? false) || (appProvider?.isCareProvider ?? false);

    final String welcomeText = isDoctor
        ? 'Namaste Dr. $userName!\n\n'
              'I am ConnectWell Sathi, your navigation guide. I can help you with:\n\n'
              '• Managing visits & clinic hours\n'
              '• Updating your clinician profile\n'
              '• Verification status\n'
              '• Urgent help contacts in Nepal\n\n'
              'Note: I do not diagnose conditions or replace clinical judgment.'
        : 'Namaste $userName!\n\n'
              'I am ConnectWell Sathi, your navigation guide. I can help you with:\n\n'
              '• Booking a visit in Clinicians\n'
              '• Guided breathing & health guides in Library\n'
              '• Finding nearby clinics & hospitals\n'
              '• Emergency helpline numbers in Nepal\n\n'
              'Note: I do not diagnose conditions or replace a clinician.';

    _messages.add(
      ChatMessage(text: welcomeText, isUser: false, timestamp: DateTime.now()),
    );
  }

  void _sendMessage(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;

    setState(() {
      _messages.add(
        ChatMessage(text: clean, isUser: true, timestamp: DateTime.now()),
      );
      _isTyping = true;
    });

    _messageController.clear();
    _scrollToBottom();

    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _messages.add(
          ChatMessage(
            text: _generateResponse(clean),
            isUser: false,
            timestamp: DateTime.now(),
          ),
        );
      });
      _scrollToBottom();
    });
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 80), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _generateResponse(String query) {
    final lowerQuery = query.toLowerCase();
    final appProvider = _maybeProvider(context);
    final isDoctor =
        (appProvider?.isDoctor ?? false) || (appProvider?.isCareProvider ?? false);

    // Urgent / crisis routing first
    if (RegExp(
      r'suicide|self.?harm|hurt myself|kill myself|crisis|emergency|ambulance|urgent|chest pain',
    ).hasMatch(lowerQuery)) {
      return '**Urgent help in Nepal**\n\n'
          'Do not wait for an online message. Please call immediately:\n\n'
          '• **1166** — Suicide prevention helpline (Mental Hospital, Lagankhel)\n'
          '• **102** — Ambulance\n'
          '• **100** — Nepal Police\n'
          '• **101** — Fire brigade';
    }

    if (lowerQuery.contains('appointment') ||
        lowerQuery.contains('book') ||
        lowerQuery.contains('schedule') ||
        lowerQuery.contains('visit')) {
      if (isDoctor) {
        return '**Managing Visits & Hours**\n\n'
            '1. Open the **Visits** tab to review pending or confirmed visits.\n'
            '2. Tap **Clinic hours** to publish your available days and times.\n'
            '3. Confirm, chat, join calls, or mark completed visits directly from each visit card.';
      }
      return '**Booking a Visit**\n\n'
          '1. Open the **Clinicians** tab to browse verified providers.\n'
          '2. Tap **View times** to pick an available Nepal-time slot.\n'
          '3. Choose video, voice, or chat and submit your request.\n'
          '4. Track confirmations and join from the **Visits** tab.';
    }

    if (lowerQuery.contains('self-care') ||
        lowerQuery.contains('selfcare') ||
        lowerQuery.contains('breath') ||
        lowerQuery.contains('stress') ||
        lowerQuery.contains('wellness') ||
        lowerQuery.contains('library') ||
        lowerQuery.contains('article')) {
      return '**Library & Self-Care**\n\n'
          'Open the **Library** tab for:\n\n'
          '• **Guided breathing** (Box 4-4-4-4 & Calming 4-7-8)\n'
          '• **Searchable health guides** across mental wellness, heart health, and nutrition\n'
          '• **Saved bookmarks** stored locally on your device';
    }

    if (lowerQuery.contains('hospital') ||
        lowerQuery.contains('clinic') ||
        lowerQuery.contains('nearby') ||
        lowerQuery.contains('healthcare')) {
      return '**Nearby Facilities**\n\n'
          'Tap the **location pin icon** in the top bar to search nearby hospitals and clinics using OpenStreetMap. Make sure location access is allowed for accurate distance sorting.';
    }

    if (lowerQuery.contains('profile') ||
        lowerQuery.contains('account') ||
        lowerQuery.contains('edit')) {
      return '**Your Profile**\n\n'
          'Open the **Profile** tab to update your contact details, medical history, photo, or open **Settings** for dark mode, password change, and account deletion requests.';
    }

    if (lowerQuery.contains('setting') ||
        lowerQuery.contains('dark') ||
        lowerQuery.contains('theme') ||
        lowerQuery.contains('password')) {
      return '**App Settings**\n\n'
          'Go to **Profile → Settings** to switch between light and dark theme, change your password, review Privacy/Terms, or request account deletion.';
    }

    if (lowerQuery.contains('video') ||
        lowerQuery.contains('call') ||
        lowerQuery.contains('consult') ||
        lowerQuery.contains('chat')) {
      return '**Consultations**\n\n'
          'Confirmed visits can be joined from **Visits** starting 10 minutes before the scheduled Nepal time through the end of the 30-minute window:\n\n'
          '• **Video** or **Voice** call via Agora\n'
          '• **Private chat** linked to your confirmed visit';
    }

    if (isDoctor &&
        (lowerQuery.contains('verif') || lowerQuery.contains('credential'))) {
      return '**Clinician Verification**\n\n'
          'An independent administrator reviews your license before your profile accepts bookings. You can still configure your clinic hours while waiting.\n\n'
          'Questions? Email **connectwellnepal@gmail.com** (do not send patient records).';
    }

    if (lowerQuery.contains('help') ||
        lowerQuery.contains('support') ||
        lowerQuery.contains('contact') ||
        lowerQuery.contains('email')) {
      return '**Support & Contact**\n\n'
          '• Email: **connectwellnepal@gmail.com**\n'
          '• Website: **www.connectwellnepal.org**\n\n'
          'Please do not email medical records or student details. For emergencies in Nepal, call **102** (Ambulance) or **1166** (Mental health helpline).';
    }

    if (lowerQuery.contains('hello') ||
        lowerQuery.contains('hi') ||
        lowerQuery.contains('hey') ||
        lowerQuery.contains('namaste')) {
      return 'Namaste! Ask me about **booking visits**, **Library & breathing**, **nearby clinics**, **video/chat calls**, **Settings**, or **emergency numbers**.';
    }

    if (lowerQuery.contains('thank')) {
      return 'You are welcome! Take care, and reach out anytime you need help finding something in the app.';
    }

    return 'I am a simple navigation guide (not a clinician). I can help with:\n\n'
        '• **Visits & Booking**\n'
        '• **Library & Guided Breathing**\n'
        '• **Nearby Clinics**\n'
        '• **Profile & Settings**\n'
        '• **Emergency numbers (102 / 1166)**\n\n'
        'Try tapping one of the quick chips above.';
  }

  List<TextSpan> _parseBoldSpans(String text, TextStyle base) {
    final spans = <TextSpan>[];
    final parts = text.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(
        TextSpan(
          text: parts[i],
          style: i.isOdd ? base.copyWith(fontWeight: FontWeight.w700) : base,
        ),
      );
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final appProvider = _maybeProvider(context, listen: true);
    final isDoctor =
        (appProvider?.isDoctor ?? false) || (appProvider?.isCareProvider ?? false);

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.auto_awesome_outlined,
                color: colors.onPrimaryContainer,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ConnectWell Sathi',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Navigation guide · Not a clinician',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'New conversation',
            onPressed: () {
              setState(() {
                _messages.clear();
                _addWelcomeMessage();
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                _buildQuickChip('Emergency help', 'Emergency numbers'),
                _buildQuickChip('Book a visit', 'How do I book an appointment?'),
                _buildQuickChip('Breathing & library', 'Tell me about breathing and self-care'),
                _buildQuickChip('Nearby clinics', 'Show me nearby hospitals'),
                if (isDoctor) _buildQuickChip('Verification', 'Check my verification status'),
                _buildQuickChip('Settings', 'How do I change settings?'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isTyping) {
                  return _buildTypingIndicator(colors);
                }
                return _buildMessageBubble(_messages[index], isDark, colors);
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(color: colors.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Ask how to navigate the app...',
                        filled: true,
                        fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.55),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                      onSubmitted: _sendMessage,
                      textInputAction: TextInputAction.send,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _sendMessage(_messageController.text),
                    child: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(String label, String query) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 12.5)),
        onPressed: () => _sendMessage(query),
      ),
    );
  }

  Widget _buildMessageBubble(
    ChatMessage message,
    bool isDark,
    ColorScheme colors,
  ) {
    final textStyle = TextStyle(
      color: message.isUser ? Colors.white : colors.onSurface,
      fontSize: 14.5,
      height: 1.45,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isUser) ...[
            CircleAvatar(
              radius: 15,
              backgroundColor: colors.primaryContainer,
              child: Icon(
                Icons.auto_awesome_outlined,
                color: colors.onPrimaryContainer,
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: message.isUser
                    ? (isDark ? const Color(0xFF2C4C8A) : AppColors.primaryNavyBlue)
                    : colors.surfaceContainerHighest.withValues(alpha: 0.7),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(message.isUser ? 16 : 4),
                  bottomRight: Radius.circular(message.isUser ? 4 : 16),
                ),
              ),
              child: RichText(
                text: TextSpan(
                  children: _parseBoldSpans(message.text, textStyle),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: colors.primaryContainer,
            child: Icon(
              Icons.auto_awesome_outlined,
              color: colors.onPrimaryContainer,
              size: 16,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Typing...',
              style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}
