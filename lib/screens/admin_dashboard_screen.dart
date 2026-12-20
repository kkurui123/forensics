import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../widgets/dashboard_components.dart';
import 'admin_audit_log_screen.dart';
import 'admin_change_guard_role_screen.dart';
import 'admin_create_account_screen.dart';
import 'guard_management_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const AdminDashboardScreen({super.key, required this.user});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _incidents = [];
  List<Map<String, dynamic>> _recoveryRequests = [];

  bool _isLoading = true;
  String? _errorMessage;

  String get _email => (widget.user['email'] ?? '').toString();

  String get _fullName =>
      (widget.user['full_name'] ?? widget.user['name'] ?? 'Admin').toString();

  String get _profilePhotoUrl =>
      (widget.user['profile_photo_url'] ?? '').toString();

  String get _initial {
    final name = _fullName.trim();
    return name.isEmpty ? 'A' : name[0].toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final users = await ApiService.instance.getAdminUsers();

      List<Map<String, dynamic>> incidents = [];
      List<Map<String, dynamic>> recoveryRequests = [];

      try {
        incidents = await ApiService.instance.getAdminIncidents();
      } catch (_) {
        incidents = [];
      }

      try {
        recoveryRequests = await ApiService.instance.getAdminRecoveryRequests();
      } catch (_) {
        recoveryRequests = [];
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _users = users;
        _incidents = incidents;
        _recoveryRequests = recoveryRequests;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not load admin data. Please try again.';

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });
    }
  }

  void _openGuardManagement() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const GuardManagementScreen(),
      ),
    );
  }

  void _openChangeGuardRole() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AdminChangeGuardRoleScreen(),
      ),
    );
  }

  void _openCreateAccount() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AdminCreateAccountScreen(),
      ),
    );
  }

  void _openAuditLog() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AdminAuditLogScreen(),
      ),
    );
  }

  void _openIncidentOversight() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _OversightSheet(
          title: 'Incident Oversight',
          subtitle: 'Review incidents across all zones. Open a case only after '
              'reviewing the Supervisor and Forensic Officer records.',
          icon: Icons.fact_check_outlined,
          items: _incidents,
          emptyText: 'No incidents available.',
          itemBuilder: (incident) {
            final status =
                (incident['status'] ?? 'UNKNOWN').toString().toUpperCase();
            final priority =
                (incident['priority'] ?? 'MEDIUM').toString().toUpperCase();

            return _OversightTile(
              title: (incident['title'] ?? 'Untitled incident').toString(),
              subtitle:
                  '${(incident['zone'] ?? 'No zone').toString()} • $priority',
              badge: status,
              icon: Icons.report_problem_outlined,
            );
          },
        );
      },
    );
  }

  void _openRecoveryRequests() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _OversightSheet(
          title: 'Recovery Requests',
          subtitle: 'Review requests to reopen closed or unavailable cases. '
              'Recovery should never silently change a closed record.',
          icon: Icons.restore_page_outlined,
          items: _recoveryRequests,
          emptyText: 'No recovery requests available.',
          itemBuilder: (request) {
            final status =
                (request['status'] ?? 'PENDING').toString().toUpperCase();

            return _OversightTile(
              title: (request['reason'] ?? 'Recovery request').toString(),
              subtitle:
                  'Incident: ${(request['incident_id'] ?? 'Unknown').toString()}',
              badge: status,
              icon: Icons.history_rounded,
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F9FE),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 92,
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
              child: CircleAvatar(
                radius: 21,
                backgroundColor: Colors.white,
                backgroundImage: _profilePhotoUrl.isEmpty
                    ? null
                    : NetworkImage(
                        _profilePhotoUrl.startsWith('http')
                            ? _profilePhotoUrl
                            : '${ApiService.baseUrl}$_profilePhotoUrl',
                      ),
                child: _profilePhotoUrl.isEmpty
                    ? Text(
                        _initial,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: dashboardBlue,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Admin Console',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0A3D91),
                Color(0xFF0D47A1),
                Color(0xFF1E88E5),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Log out',
            onPressed: () => logoutFromDashboard(context),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: RefreshIndicator(
              color: dashboardBlue,
              onRefresh: _loadDashboard,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                children: [
                  DashboardWelcome(
                    role: 'ADMIN',
                    title: 'Manage. Review. Oversee.',
                    subtitle:
                        'Manage staff accounts, review incidents across all '
                        'zones, handle recovery requests, and protect the '
                        'integrity of every case.',
                    email: _email,
                    fullName: _fullName,
                    profilePhotoUrl: _profilePhotoUrl,
                    icon: Icons.admin_panel_settings_outlined,
                  ),
                  const SizedBox(height: 24),
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(36),
                        child: CircularProgressIndicator(
                          color: dashboardBlue,
                        ),
                      ),
                    )
                  else if (_errorMessage != null)
                    _DashboardError(
                      message: _errorMessage!,
                      onRetry: _loadDashboard,
                    )
                  else ...[
                    _SectionHeader(
                      title: 'System overview',
                      subtitle: 'Live totals across all accounts and cases.',
                      icon: Icons.insights_rounded,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _AdminStatCard(
                            icon: Icons.people_alt_rounded,
                            title: 'Total users',
                            value: '${_users.length}',
                            caption: 'All accounts',
                            color: dashboardBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _AdminStatCard(
                            icon: Icons.shield_outlined,
                            title: 'Guards',
                            value: '${_countRole('GUARD')}',
                            caption: 'Field officers',
                            color: const Color(0xFF0288D1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _AdminStatCard(
                            icon: Icons.supervisor_account_rounded,
                            title: 'Supervisors',
                            value: '${_countRole('SUPERVISOR')}',
                            caption: 'Case reviewers',
                            color: const Color(0xFF2E7D32),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _AdminStatCard(
                            icon: Icons.biotech_outlined,
                            title: 'Forensic',
                            value: '${_countRole('FORENSIC_OFFICER')}',
                            caption: 'Investigators',
                            color: const Color(0xFF7B1FA2),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _AdminStatCard(
                            icon: Icons.fact_check_outlined,
                            title: 'Open incidents',
                            value: '${_countOpenIncidents()}',
                            caption: 'Require attention',
                            color: const Color(0xFFEF6C00),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _AdminStatCard(
                            icon: Icons.restore_page_outlined,
                            title: 'Recovery',
                            value: '${_recoveryRequests.length}',
                            caption: 'Pending requests',
                            color: const Color(0xFF00897B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _AdminStatCard(
                      icon: Icons.block_rounded,
                      title: 'Suspended accounts',
                      value: '${_countSuspended()}',
                      caption: 'Accounts blocked from accessing the system.',
                      color: const Color(0xFFD32F2F),
                      wide: true,
                    ),
                    const SizedBox(height: 28),
                    _SectionHeader(
                      title: 'Administration',
                      subtitle:
                          'Account management, oversight, and case integrity.',
                      icon: Icons.admin_panel_settings_outlined,
                    ),
                    const SizedBox(height: 14),
                    DashboardFeatureGrid(
                      children: [
                        DashboardFeatureCard(
                          title: 'User & Staff Management',
                          description:
                              'View users, suspend or activate accounts, '
                              'change roles, and delete accounts.',
                          icon: Icons.manage_accounts_rounded,
                          onTap: _openGuardManagement,
                        ),
                        DashboardFeatureCard(
                          title: 'Create Staff Account',
                          description:
                              'Create Supervisor or Forensic Officer login '
                              'accounts.',
                          icon: Icons.person_add_alt_1_rounded,
                          iconColor: const Color(0xFF1565C0),
                          iconBackground: const Color(0xFFE3F2FD),
                          onTap: _openCreateAccount,
                        ),
                        DashboardFeatureCard(
                          title: 'Promote Guard',
                          description: 'Promote an existing guard account to '
                              'supervisor.',
                          icon: Icons.upgrade_rounded,
                          iconColor: const Color(0xFFEF6C00),
                          iconBackground: const Color(0xFFFFF3E0),
                          onTap: _openChangeGuardRole,
                        ),
                        DashboardFeatureCard(
                          title: 'Incident Oversight',
                          description:
                              'Review incidents across all zones and monitor '
                              'the full case lifecycle.',
                          icon: Icons.fact_check_outlined,
                          iconColor: const Color(0xFF00897B),
                          iconBackground: const Color(0xFFE0F2F1),
                          onTap: _openIncidentOversight,
                        ),
                        DashboardFeatureCard(
                          title: 'Recovery Requests',
                          description: 'Review requests to reopen closed or '
                              'unavailable cases.',
                          icon: Icons.restore_page_outlined,
                          iconColor: const Color(0xFF7B1FA2),
                          iconBackground: const Color(0xFFF3E5F5),
                          onTap: _openRecoveryRequests,
                        ),
                        DashboardFeatureCard(
                          title: 'Audit Log',
                          description:
                              'Trace approvals, suspensions, deletions, role '
                              'changes, and recovery decisions.',
                          icon: Icons.policy_outlined,
                          iconColor: const Color(0xFF5D4037),
                          iconBackground: const Color(0xFFEFEBE9),
                          onTap: _openAuditLog,
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    const _SystemIntegrityNote(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  int _countRole(String role) {
    return _users
        .where(
          (user) => (user['role'] ?? '').toString().toUpperCase() == role,
        )
        .length;
  }

  int _countOpenIncidents() {
    const closedStatuses = {
      'CLOSED',
      'RESOLVED',
      'REJECTED',
      'CANCELLED',
      'COMPLETED',
    };

    return _incidents.where((incident) {
      final status = (incident['status'] ?? '').toString().toUpperCase();
      return !closedStatuses.contains(status);
    }).length;
  }

  int _countSuspended() {
    return _users
        .where(
          (user) =>
              user['is_suspended'] == true ||
              (user['status'] ?? '').toString().toUpperCase() == 'SUSPENDED',
        )
        .length;
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            color: dashboardBlue,
            size: 21,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: dashboardInk,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: dashboardMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminStatCard extends StatelessWidget {
  const _AdminStatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    this.caption,
    this.wide = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final String? caption;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: wide
          ? Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF78909C),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            value,
                            style: TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              color: color,
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              caption ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF90A4AE),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: color, size: 21),
                    ),
                    const Spacer(),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    color: color,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF546E7A),
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    caption!,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF90A4AE),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFEF5350),
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF37474F),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _SystemIntegrityNote extends StatelessWidget {
  const _SystemIntegrityNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F1FB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFCDE1F5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.verified_user_outlined,
            color: Color(0xFF1565C0),
            size: 21,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Admin actions are sensitive. Suspensions, deletions, role '
              'changes, and account creation are recorded in the audit log.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: const Color(0xFF1565C0).withValues(alpha: 0.9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OversightSheet extends StatelessWidget {
  const _OversightSheet({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.items,
    required this.emptyText,
    required this.itemBuilder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Map<String, dynamic>> items;
  final String emptyText;
  final Widget Function(Map<String, dynamic> item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF3F9FE),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(26),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFB0BEC5),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F2FD),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        icon,
                        color: const Color(0xFF1565C0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: dashboardInk,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: dashboardMuted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            emptyText,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: dashboardMuted,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          return itemBuilder(items[index]);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OversightTile extends StatelessWidget {
  const _OversightTile({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE0E7EE),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F2FD),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF1565C0),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: dashboardInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: dashboardMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF455A64),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
