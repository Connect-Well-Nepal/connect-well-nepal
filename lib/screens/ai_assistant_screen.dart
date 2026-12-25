import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/utils/colors.dart';

/// AI Assistant Screen - Helps users navigate app features
///
/// Features:
/// - Chat-like interface
/// - Quick action buttons for common questions
/// - Context-aware responses based on user role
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

  void _addWelcomeMessage() {
    final appProvider = context.read<AppProvider>();
    final userName = appProvider.currentUser?.firstName ?? 'there';
    final isDoctor = appProvider.isDoctor || appProvider.isCareProvider;

    String welcomeText;
    if (isDoctor) {
      welcomeText = "Hello Dr. $userName! 👋\n\nI'm your Connect Well assistant. I can help you with:\n\n"
          "• Managing your appointments\n"
          "• Setting up your profile\n"
          "• Understanding consultation features\n"
          "• Navigating the dashboard\n\n"
          "How can I help you today?";
    } else {
      welcomeText = "Hello $userName! 👋\n\nI'm your Connect Well assistant. I can help you with:\n\n"
          "• Finding nearby healthcare\n"
          "• Booking appointments\n"
          "• Self-care resources\n"
          "• Understanding app features\n\n"
          "What would you like to know?";
    }

    _messages.add(ChatMessage(
      text: welcomeText,
      isUser: false,
      timestamp: DateTime.now(),
    ));
  }

  void _sendMessage(String text) {
    if (text.trim().isEmpty) return;

    setState(() {
      _messages.add(ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _isTyping = true;
    });

    _messageController.clear();
    _scrollToBottom();

    // Simulate AI thinking delay
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() {
          _isTyping = false;
          _messages.add(ChatMessage(
            text: _generateResponse(text),
            isUser: false,
            timestamp: DateTime.now(),
          ));
        });
        _scrollToBottom();
      }
    });
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _generateResponse(String query) {
    final lowerQuery = query.toLowerCase();
    final appProvider = context.read<AppProvider>();
    final isDoctor = appProvider.isDoctor || appProvider.isCareProvider;

    // Urgent safety / emergency routing (Nepal)
    if (RegExp(
      r'suicide|self.?harm|hurt myself|kill myself|emergency|ambulance|crisis|आत्महत्या|आपतकालीन',
    ).hasMatch(lowerQuery)) {
      return "Urgent help in Nepal\n\n"
          "Do not wait for an online reply. Call immediately:\n"
          "• 1166 — Mental health & suicide prevention helpline\n"
          "• 102 — Ambulance\n"
          "• 100 — Police\n"
          "• 101 — Fire brigade";
    }

    // Appointment related
    if (lowerQuery.contains('appointment') || lowerQuery.contains('book') || lowerQuery.contains('schedule')) {
      if (isDoctor) {
        return "Managing Appointments\n\n"
            "As a healthcare provider, you can:\n\n"
            "1. View Schedule — Open your Visits tab to see upcoming appointments\n"
            "2. Confirm / Decline — Manage patient requests from your schedule\n"
            "3. Set Clinic Hours — Update your available days, hours, and fee\n\n"
            "Would you like to know more about any of these features?";
      } else {
        return "Booking Appointments\n\n"
            "To book an appointment:\n\n"
            "1. Open the Clinicians tab to browse verified providers\n"
            "2. Tap View times on a clinician\n"
            "3. Choose an available slot (Nepal time) and send your request\n\n"
            "You can track confirmations and chat in the Appointments tab.";
      }
    }

    // Self-care related
    if (lowerQuery.contains('self-care') || lowerQuery.contains('selfcare') ||
        lowerQuery.contains('meditation') || lowerQuery.contains('wellness')) {
      return "Self-Care Hub\n\n"
          "Access self-care tools from Home or the Resources tab:\n\n"
          "• Meditation — Mindful breathing guidance\n"
          "• Exercise — Quick wellness articles\n"
          "• Nutrition — Healthy eating tips\n"
          "• Mental Health — Stress management resources";
    }

    // Nearby healthcare
    if (lowerQuery.contains('hospital') || lowerQuery.contains('clinic') ||
        lowerQuery.contains('nearby') || lowerQuery.contains('healthcare')) {
      return "Nearby Healthcare\n\n"
          "Tap the location pin icon in the top bar to browse nearby clinics and hospitals.\n\n"
          "Make sure location services are enabled for accurate results.";
    }

    // Profile related
    if (lowerQuery.contains('profile') || lowerQuery.contains('account') || lowerQuery.contains('edit')) {
      if (isDoctor) {
        return "Your Clinician Profile\n\n"
            "Keep your profile complete:\n\n"
            "1. Tap Profile in the navigation bar\n"
            "2. Review your specialty, qualification, and hospital affiliation\n"
            "3. Set your clinic hours and consultation fee\n"
            "4. Upload a profile photo";
      } else {
        return "Your Profile\n\n"
            "Keep your account updated in the Profile tab:\n\n"
            "1. Update your name and phone number\n"
            "2. Upload a profile photo\n"
            "3. Manage theme and privacy settings";
      }
    }

    // Settings related
    if (lowerQuery.contains('setting') || lowerQuery.contains('dark') ||
        lowerQuery.contains('notification') || lowerQuery.contains('theme')) {
      return "App Settings\n\n"
          "Open Settings from the Profile tab:\n\n"
          "• Dark Mode — Switch between light and dark theme\n"
          "• Privacy Policy & Terms of Service\n"
          "• Change Password & Account actions";
    }

    // Consultation/Video call
    if (lowerQuery.contains('video') || lowerQuery.contains('call') ||
        lowerQuery.contains('consult') || lowerQuery.contains('chat')) {
      return "Consultations\n\n"
          "In the current preview, Connect Well Nepal supports:\n\n"
          "• Online Chat — Opens 10 minutes before a confirmed visit\n"
          "• In-Person Visits — For participating clinics\n\n"
          "Live audio/video calling is paused until the free-tier verification gate is enabled.";
    }

    // Doctor verification
    if (isDoctor && (lowerQuery.contains('verif') || lowerQuery.contains('credential'))) {
      return "Clinician Verification\n\n"
          "Your credentials are reviewed by an administrator in the separate Admin Console:\n\n"
          "• Pending — Awaiting license review\n"
          "• Verified — Eligible to accept patient requests\n\n"
          "Questions about verification? Email connectwellnepal@gmail.com";
    }

    // Help/Support
    if (lowerQuery.contains('help') || lowerQuery.contains('support') || lowerQuery.contains('contact')) {
      return "Need More Help?\n\n"
          "• Email: connectwellnepal@gmail.com\n"
          "• Urgent mental health helpline (Nepal): 1166\n"
          "• Ambulance: 102 · Police: 100 · Fire: 101";
    }

    // Greeting
    if (lowerQuery.contains('hello') || lowerQuery.contains('hi') || lowerQuery.contains('hey')) {
      return "Hello! 👋 Great to chat with you!\n\n"
          "I can help you with:\n"
          "• Booking appointments\n"
          "• Finding nearby healthcare\n"
          "• Self-care tips\n"
          "• App features\n\n"
          "Just ask away!";
    }

    // Thank you
    if (lowerQuery.contains('thank') || lowerQuery.contains('thanks')) {
      return "You're welcome! 😊\n\n"
          "I'm always here to help. Feel free to ask if you have more questions!\n\n"
          "Stay healthy! 💚";
    }

    // Default response
    return "I understand you're asking about \"$query\".\n\n"
        "I can help you with:\n\n"
        "• 📅 Appointments & Booking\n"
        "• 🏥 Nearby Healthcare\n"
        "• 🧘 Self-Care Features\n"
        "• 👤 Profile Management\n"
        "• ⚙️ App Settings\n"
        "• 📹 Video Consultations\n\n"
        "Try asking about any of these topics, or rephrase your question!";
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appProvider = context.watch<AppProvider>();
    final isDoctor = appProvider.isDoctor || appProvider.isCareProvider;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF1B263B) : Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primaryNavyBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.psychology_rounded,
                color: AppColors.primaryNavyBlue,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Health Assistant',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.primaryNavyBlue,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.successGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Powered by AI',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white54 : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: isDark ? Colors.white70 : AppColors.textSecondary,
            ),
            onPressed: () {
              setState(() {
                _messages.clear();
                _addWelcomeMessage();
              });
            },
            tooltip: 'New conversation',
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick action chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildQuickChip('📅 Appointments', 'How do I book an appointment?'),
                  _buildQuickChip('🏥 Nearby Healthcare', 'Show me nearby hospitals'),
                  _buildQuickChip('🧘 Self-Care', 'Tell me about self-care features'),
                  if (isDoctor) _buildQuickChip('✅ Verification', 'Check my verification status'),
                  _buildQuickChip('⚙️ Settings', 'How do I change settings?'),
                ],
              ),
            ),
          ),

          const Divider(height: 1),

          // Chat messages
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isTyping) {
                  return _buildTypingIndicator(isDark);
                }
                return _buildMessageBubble(_messages[index], isDark);
              },
            ),
          ),

          // Input field
          Container(
            padding: EdgeInsets.fromLTRB(
              16, 12, 16, 12 + MediaQuery.of(context).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2A3A) : Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Ask me anything...',
                      hintStyle: TextStyle(
                        color: isDark ? Colors.white38 : AppColors.textSecondary,
                      ),
                      filled: true,
                      fillColor: isDark 
                          ? Colors.white.withValues(alpha: 0.1)
                          : AppColors.backgroundOffWhite,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    style: TextStyle(
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                    onSubmitted: _sendMessage,
                    textInputAction: TextInputAction.send,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.primaryNavyBlue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 22),
                    onPressed: () => _sendMessage(_messageController.text),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(String label, String query) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white : AppColors.primaryNavyBlue,
          ),
        ),
        backgroundColor: isDark 
            ? Colors.white.withValues(alpha: 0.1)
            : AppColors.primaryNavyBlue.withValues(alpha: 0.1),
        side: BorderSide(
          color: isDark 
              ? Colors.white24 
              : AppColors.primaryNavyBlue.withValues(alpha: 0.3),
        ),
        onPressed: () => _sendMessage(query),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isUser) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryNavyBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.psychology_rounded,
                color: AppColors.primaryNavyBlue,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: message.isUser
                    ? AppColors.primaryNavyBlue
                    : (isDark ? const Color(0xFF2D3B4E) : const Color(0xFFF5F5F5)),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(message.isUser ? 16 : 4),
                  bottomRight: Radius.circular(message.isUser ? 4 : 16),
                ),
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: message.isUser
                      ? Colors.white
                      : (isDark ? Colors.white : AppColors.textPrimary),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (message.isUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.secondaryCrimsonRed,
              child: Text(
                context.read<AppProvider>().currentUser?.initials ?? 'U',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryNavyBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.psychology_rounded,
              color: AppColors.primaryNavyBlue,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2D3B4E) : const Color(0xFFF5F5F5),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(0),
                const SizedBox(width: 4),
                _buildDot(1),
                const SizedBox(width: 4),
                _buildDot(2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 600 + (index * 200)),
      builder: (context, value, child) {
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppColors.primaryNavyBlue.withValues(alpha: 0.3 + (value * 0.7)),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }
}

/// Chat message model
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
