import 'package:flutter/material.dart';
import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/services/database_service.dart';
import 'package:connect_well_nepal/utils/colors.dart';

/// AdminVerificationScreen - Admin interface to verify doctors and care providers
///
/// Supports both standalone use (from Settings) and embedded use inside
/// the dedicated Admin Console app (`AdminHomeScreen`).
class AdminVerificationScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onVerified;
  final Future<List<UserModel>> Function()? loadPending;
  final Future<void> Function(String doctorId)? verifyDoctor;

  const AdminVerificationScreen({
    super.key,
    this.embedded = false,
    this.onVerified,
    this.loadPending,
    this.verifyDoctor,
  });

  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState extends State<AdminVerificationScreen> {
  final DatabaseService _databaseService = DatabaseService();
  List<UserModel> _pendingDoctors = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPendingVerifications();
  }

  Future<void> _loadPendingVerifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final doctors = widget.loadPending != null
          ? await widget.loadPending!()
          : await _databaseService.getPendingDoctorVerifications();
      if (mounted) {
        setState(() {
          _pendingDoctors = doctors;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error loading pending verifications: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _verifyDoctor(UserModel doctor) async {
    final hasLicense = (doctor.licenseNumber ?? '').trim().isNotEmpty;
    if (!hasLicense) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A license number must be on file before verifying this clinician.',
            ),
            backgroundColor: AppColors.secondaryCrimsonRed,
          ),
        );
      }
      return;
    }

    try {
      if (widget.verifyDoctor != null) {
        await widget.verifyDoctor!(doctor.id);
      } else {
        await _databaseService.verifyDoctor(doctor.id);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${doctor.name} has been verified'),
            backgroundColor: AppColors.successGreen,
          ),
        );
        widget.onVerified?.call();
        await _loadPendingVerifications();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error verifying clinician: $e'),
            backgroundColor: AppColors.secondaryCrimsonRed,
          ),
        );
      }
    }
  }

  Widget _buildAvatar(UserModel doctor, double radius, double fontSize) {
    final url = doctor.profileImageUrl?.trim() ?? '';
    final hasUrl = url.startsWith('http://') || url.startsWith('https://');
    final initial = doctor.name.isNotEmpty ? doctor.name[0].toUpperCase() : 'C';
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primaryNavyBlue.withValues(alpha: 0.12),
      backgroundImage: hasUrl ? NetworkImage(url) : null,
      onBackgroundImageError: hasUrl ? (_, _) {} : null,
      child: hasUrl
          ? null
          : Text(
              initial,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
    );
  }

  void _showDoctorDetails(UserModel doctor) {
    final theme = Theme.of(context);
    final hasLicense = (doctor.licenseNumber ?? '').trim().isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          maxChildSize: 0.94,
          minChildSize: 0.5,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            _buildAvatar(doctor, 36, 28),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doctor.name,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(doctor.roleDisplayName),
                                      ),
                                      if ((doctor.specialty ?? '').isNotEmpty)
                                        Text(
                                          doctor.specialty!,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    doctor.email,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 16),
                        _buildDetailRow(
                          'License Number',
                          hasLicense ? doctor.licenseNumber! : 'Not provided',
                          Icons.badge_outlined,
                        ),
                        const SizedBox(height: 12),
                        _buildDetailRow(
                          'Qualification',
                          doctor.qualification ?? 'Not provided',
                          Icons.school_outlined,
                        ),
                        const SizedBox(height: 12),
                        _buildDetailRow(
                          'Experience',
                          '${doctor.yearsOfExperience ?? 0} years',
                          Icons.work_outline,
                        ),
                        const SizedBox(height: 12),
                        _buildDetailRow(
                          'Hospital Affiliation',
                          doctor.hospitalAffiliation ?? 'Not provided',
                          Icons.local_hospital_outlined,
                        ),
                        if ((doctor.bio ?? '').isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildDetailRow(
                            'Bio',
                            doctor.bio!,
                            Icons.description_outlined,
                          ),
                        ],
                        if (!hasLicense) ...[
                          const SizedBox(height: 16),
                          Card(
                            elevation: 0,
                            color: theme.colorScheme.errorContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Cannot verify yet: license number is required by Firestore security rules.',
                                      style: TextStyle(
                                        color:
                                            theme.colorScheme.onErrorContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Close'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: hasLicense
                                ? () {
                                    Navigator.pop(sheetContext);
                                    _verifyDoctor(doctor);
                                  }
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.successGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Verify Clinician'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(value, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 56,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _loadPendingVerifications,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        : _pendingDoctors.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 56,
                    color: AppColors.successGreen,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No pending verifications',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All registered clinicians have been reviewed.',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _loadPendingVerifications,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ),
          )
        : RefreshIndicator(
            onRefresh: _loadPendingVerifications,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _pendingDoctors.length,
              itemBuilder: (context, index) =>
                  _buildDoctorCard(_pendingDoctors[index]),
            ),
          );

    if (widget.embedded) return body;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Clinician Verification'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadPendingVerifications,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildDoctorCard(UserModel doctor) {
    final theme = Theme.of(context);
    final hasLicense = (doctor.licenseNumber ?? '').trim().isNotEmpty;
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showDoctorDetails(doctor),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _buildAvatar(doctor, 26, 20),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${doctor.roleDisplayName} · ${doctor.specialty ?? 'No specialty'}',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          hasLicense ? Icons.badge_outlined : Icons.warning_amber,
                          size: 14,
                          color: hasLicense
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.error,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            hasLicense
                                ? doctor.licenseNumber!
                                : 'Missing license number',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: hasLicense
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
