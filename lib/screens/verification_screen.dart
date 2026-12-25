import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/user_model.dart';
import 'main_screen.dart';
import 'auth_screen.dart';

class VerificationScreen extends StatefulWidget {
  final String email;
  final UserRole role;
  final bool inviteOnly;
  const VerificationScreen({
    super.key,
    required this.email,
    required this.role,
    this.inviteOnly = false,
  });
  @override
  State<VerificationScreen> createState() => _Verify();
}

class _Verify extends State<VerificationScreen> {
  bool busy = false;
  String message = '';
  Future<void> check(bool resend) async {
    final p = context.read<AppProvider>();
    final auth = FirebaseAuth.instance;
    setState(() => busy = true);
    try {
      final current = auth.currentUser;
      if (current == null) {
        message = 'Please sign in again to verify your email.';
        return;
      }
      if (resend) {
        await current.sendEmailVerification();
        message = 'Link sent. Check your inbox.';
        return;
      }
      await current.reload();
      if (auth.currentUser?.emailVerified != true) {
        message = 'Open the email link first, then try again.';
        return;
      }
      await auth.currentUser?.getIdToken(true);
      await p.refreshUser();
      if (p.currentUser == null) {
        message = 'Could not load your profile. Try again.';
        return;
      }
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainScreen()),
          (_) => false,
        );
      }
    } catch (_) {
      message = 'Could not verify your email. Wait a moment and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mark_email_unread_outlined, size: 44),
            const SizedBox(height: 18),
            Text(
              'Verify your email',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              widget.inviteOnly
                  ? 'Send a verification link to ${widget.email}, then open it to continue.'
                  : 'Open the verification link sent to ${widget.email}.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: busy ? null : () => check(false),
              child: const Text('I verified my email'),
            ),
            TextButton(
              onPressed: busy ? null : () => check(true),
              child: Text(widget.inviteOnly ? 'Send verification link' : 'Resend link'),
            ),
            Text(message),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      await context.read<AppProvider>().logout();
                      if (context.mounted) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const AuthScreen()),
                          (_) => false,
                        );
                      }
                    },
              child: const Text('Back to sign in'),
            ),
          ],
        ),
      ),
    ),
  );
}
