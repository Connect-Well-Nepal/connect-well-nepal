import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/providers/app_provider.dart';
import 'package:connect_well_nepal/services/database_service.dart';
import 'package:connect_well_nepal/utils/colors.dart';
import 'admin_verification_screen.dart';

/// AdminGate - Enforces verified email + Firebase custom claim `admin == true`.
///
/// The Admin Console is intentionally separate from the Patient & Healthcare app.
/// Self-signup and guest access are disabled; only pre-approved admins with
/// custom claim `admin: true` can enter.
class AdminGate extends StatefulWidget {
  const AdminGate({super.key});

  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  bool _checking = true;
  bool _isAdmin = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _checkClaims(forceRefresh: false);
  }

  Future<void> _checkClaims({required bool forceRefresh}) async {
    setState(() {
      _checking = true;
      _statusMessage = null;
    });
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isAdmin = false;
          _checking = false;
        });
      }
      return;
    }

    try {
      await user.reload();
      final refreshed = FirebaseAuth.instance.currentUser;
      if (refreshed == null) {
        if (mounted) {
          setState(() {
            _isAdmin = false;
            _checking = false;
          });
        }
        return;
      }
      final token = await refreshed.getIdTokenResult(forceRefresh);
      final verified = refreshed.emailVerified;
      final adminClaim = token.claims?['admin'] == true;
      if (mounted) {
        setState(() {
          _isAdmin = verified && adminClaim;
          _checking = false;
          if (!verified) {
            _statusMessage =
                'Please verify your email address before opening the Admin Console.';
          } else if (!adminClaim) {
            _statusMessage =
                'This account (${refreshed.email ?? refreshed.uid}) does not have administrator permissions.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isAdmin = false;
          _checking = false;
          _statusMessage =
              'Could not verify administrator permissions. Check your connection and retry.';
        });
      }
    }
  }

  Future<void> _signOut() async {
    await context.read<AppProvider>().logout();
    if (mounted) {
      setState(() {
        _isAdmin = false;
        _statusMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return AdminSignInScreen(
        onSignedIn: () => _checkClaims(forceRefresh: true),
      );
    }

    if (!_isAdmin) {
      return AdminAccessDeniedScreen(
        message: _statusMessage ?? 'Admin access required.',
        onRefresh: () => _checkClaims(forceRefresh: true),
        onSignOut: _signOut,
      );
    }

    return AdminHomeScreen(
      adminEmail: user.email ?? '',
      onSignOut: _signOut,
      onRefreshClaims: () => _checkClaims(forceRefresh: true),
    );
  }
}

/// Sign-in screen dedicated strictly to administrators (no self-signup, no guest mode).
class AdminSignInScreen extends StatefulWidget {
  final VoidCallback onSignedIn;
  const AdminSignInScreen({super.key, required this.onSignedIn});

  @override
  State<AdminSignInScreen> createState() => _AdminSignInScreenState();
}

class _AdminSignInScreenState extends State<AdminSignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      if (mounted) widget.onSignedIn();
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message ?? 'Sign-in failed. Check your email and password.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Sign-in failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitGoogle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await context.read<AppProvider>().signInWithGoogle();
      if (!mounted) return;
      if (result['success'] == true) {
        widget.onSignedIn();
      } else {
        setState(() {
          _error = (result['error'] ?? 'Google sign-in did not complete.')
              .toString();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Google sign-in did not complete.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.1,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 40,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Connect Well Nepal',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Admin Console',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Authorized administrators only. Patient and clinician accounts use the main Connect Well Nepal app.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _email,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Admin email',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (v) {
                            final s = (v ?? '').trim();
                            if (s.isEmpty || !s.contains('@')) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                          ),
                          validator: (v) =>
                              (v ?? '').isEmpty ? 'Enter your password' : null,
                          onFieldSubmitted: (_) => _submitEmail(),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            style: TextStyle(color: theme.colorScheme.error),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submitEmail,
                          child: Text(_busy ? 'Signing in…' : 'Sign in'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _submitGoogle,
                          icon: const Icon(Icons.login),
                          label: const Text('Continue with Google'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clear access-denied view when a non-admin signs in to the Admin Console.
class AdminAccessDeniedScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRefresh;
  final VoidCallback onSignOut;

  const AdminAccessDeniedScreen({
    super.key,
    required this.message,
    required this.onRefresh,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Console')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.gpp_maybe_outlined,
                      size: 56,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Admin access required',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: onRefresh,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Check again'),
                        ),
                        FilledButton.icon(
                          onPressed: onSignOut,
                          icon: const Icon(Icons.logout),
                          label: const Text('Sign out'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Main shell of the dedicated Connect Well Nepal Admin Console.
class AdminHomeScreen extends StatefulWidget {
  final String adminEmail;
  final VoidCallback onSignOut;
  final VoidCallback onRefreshClaims;
  final Future<List<UserModel>> Function()? loadClinicians;
  final Future<void> Function(String doctorId)? verifyDoctor;

  const AdminHomeScreen({
    super.key,
    required this.adminEmail,
    required this.onSignOut,
    required this.onRefreshClaims,
    this.loadClinicians,
    this.verifyDoctor,
  });

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final _db = DatabaseService();
  int _tab = 0;
  bool _loading = true;
  String? _error;
  List<UserModel> _clinicians = [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = widget.loadClinicians != null
          ? await widget.loadClinicians!()
          : await _db.getCliniciansForAdmin();
      if (mounted) {
        setState(() {
          _clinicians = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not load clinician directory: $e';
          _loading = false;
        });
      }
    }
  }

  List<UserModel> get _pending =>
      _clinicians.where((c) => !c.isVerifiedDoctor).toList();

  List<UserModel> get _verified =>
      _clinicians.where((c) => c.isVerifiedDoctor).toList();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final appProvider = context.read<AppProvider?>();
    final isDark = appProvider?.isDarkMode ??
        Theme.of(context).brightness == Brightness.dark;

    const destinations = [
      (Icons.pending_actions_outlined, 'Pending'),
      (Icons.verified_user_outlined, 'Verified'),
      (Icons.checklist_outlined, 'Operations'),
      (Icons.settings_outlined, 'Account'),
    ];

    final pages = [
      _buildPendingTab(context),
      _buildVerifiedTab(context),
      _buildOperationsTab(context),
      _buildAccountTab(context, isDark, appProvider),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(12),
          child: Image.asset(
            'assets/logos/logo_icon.png',
            excludeFromSemantics: true,
          ),
        ),
        title: const Text(
          'Connect Well Nepal · Admin',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh clinicians',
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              extended: true,
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.$1),
                    label: Text(d.$2),
                  ),
              ],
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: pages[_tab],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                for (final d in destinations)
                  NavigationDestination(icon: Icon(d.$1), label: d.$2),
              ],
            ),
    );
  }

  Widget _buildStatsHeader(BuildContext context) {
    final doctors = _clinicians.where((c) => c.isDoctor).length;
    final careProviders = _clinicians.where((c) => c.isCareProvider).length;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _StatCard(
          label: 'Pending review',
          value: '${_pending.length}',
          color: Colors.orange,
          icon: Icons.hourglass_top_outlined,
        ),
        _StatCard(
          label: 'Verified clinicians',
          value: '${_verified.length}',
          color: AppColors.successGreen,
          icon: Icons.verified_outlined,
        ),
        _StatCard(
          label: 'Doctors',
          value: '$doctors',
          color: AppColors.primaryNavyBlue,
          icon: Icons.medical_services_outlined,
        ),
        _StatCard(
          label: 'Care providers',
          value: '$careProviders',
          color: Colors.teal,
          icon: Icons.health_and_safety_outlined,
        ),
      ],
    );
  }

  Widget _buildPendingTab(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _buildStatsHeader(context),
          ),
        ),
        Expanded(
          child: AdminVerificationScreen(
            key: ValueKey('pending-${_pending.length}-${_loading ? 1 : 0}'),
            embedded: true,
            onVerified: _loadAll,
            loadPending: widget.loadClinicians != null
                ? () async => _pending
                : null,
            verifyDoctor: widget.verifyDoctor,
          ),
        ),
      ],
    );
  }

  Widget _buildVerifiedTab(BuildContext context) {
    final theme = Theme.of(context);
    final q = _search.trim().toLowerCase();
    final filtered = _verified.where((c) {
      if (q.isEmpty) return true;
      return [
        c.name,
        c.email,
        c.specialty ?? '',
        c.hospitalAffiliation ?? '',
        c.roleDisplayName,
      ].join(' ').toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Verified clinicians',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search by name, role, specialty, or hospital',
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const LinearProgressIndicator()
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _loadAll, child: const Text('Retry')),
                ],
              ),
            ),
          )
        else if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Text(
              'No verified clinicians match your search.',
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final c in filtered)
            Card(
              elevation: 1,
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.successGreen.withValues(alpha: 0.14),
                  foregroundColor: AppColors.successGreen,
                  child: const Icon(Icons.verified_outlined),
                ),
                title: Text(
                  c.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    c.roleDisplayName,
                    if ((c.specialty ?? '').isNotEmpty) c.specialty!,
                    if ((c.hospitalAffiliation ?? '').isNotEmpty)
                      c.hospitalAffiliation!,
                    if ((c.licenseNumber ?? '').isNotEmpty)
                      'License: ${c.licenseNumber}',
                  ].join(' · '),
                ),
                trailing: c.isAvailableNow
                    ? const Chip(
                        label: Text('Short-notice'),
                        visualDensity: VisualDensity.compact,
                      )
                    : null,
              ),
            ),
      ],
    );
  }

  Widget _buildOperationsTab(BuildContext context) {
    final theme = Theme.of(context);
    const steps = [
      (
        'Issue invitations (`clinicInvites/{email}`)',
        'Client apps cannot write invitations. Create enabled: true with role patient, doctor, or careProvider in the Firebase Console or Admin SDK using the exact verified Google email.',
        Icons.mail_outline,
      ),
      (
        'Allowlist in Cloudflare Worker (`TEST_EMAILS`)',
        'Add each approved test email to the isolated Cloudflare Worker TEST_EMAILS allowlist so booking and directory actions accept that verified token.',
        Icons.cloud_done_outlined,
      ),
      (
        'Configure in-person clinic hours (`inPersonBooking`)',
        'From the admin environment, add name, address, availableDays, availableTimeStart, and availableTimeEnd (24-hour Nepal time) on a verified clinician document.',
        Icons.local_hospital_outlined,
      ),
      (
        'Patient privacy boundary',
        'Firestore security rules intentionally block administrators from reading patient records or appointment chats directly inside client apps.',
        Icons.shield_outlined,
      ),
      (
        'Revoking access',
        'Disable clinicInvites/{email}, remove the email from TEST_EMAILS, disable the Auth user, and revoke refresh tokens.',
        Icons.block_outlined,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Admin Operations Checklist',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Follow these server-side steps for staging invitations and clinic configuration.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final step in steps)
          Card(
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: Icon(step.$3, color: theme.colorScheme.primary),
              title: Text(
                step.$1,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(step.$2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAccountTab(
    BuildContext context,
    bool isDark,
    AppProvider? appProvider,
  ) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Admin Account',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 1,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Signed in administrator'),
                subtitle: Text(
                  widget.adminEmail.isEmpty
                      ? 'Verified admin claim active'
                      : widget.adminEmail,
                ),
              ),
              if (appProvider != null) ...[
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Switch between light and dark theme'),
                  value: isDark,
                  onChanged: (_) => appProvider.toggleTheme(),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.security_outlined),
                title: const Text('Refresh admin permissions'),
                subtitle: const Text('Reload Firebase ID token claims'),
                onTap: widget.onRefreshClaims,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.logout,
                  color: AppColors.secondaryCrimsonRed,
                ),
                title: const Text(
                  'Sign out',
                  style: TextStyle(color: AppColors.secondaryCrimsonRed),
                ),
                onTap: widget.onSignOut,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'Connect Well Nepal Admin Console · © 2026',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 196,
      child: Card(
        elevation: 1,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.14),
                foregroundColor: color,
                child: Icon(icon, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      label,
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
