import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../widgets/dashboard_components.dart';
import 'guard_management_screen.dart';
import 'messages_screen.dart';
import 'registration_requests_screen.dart';
import 'supervisor_incidents_screen.dart';
import 'supervisor_ready_reports_screen.dart';

class SupervisorDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const SupervisorDashboardScreen({super.key, required this.user});

  @override
  State<SupervisorDashboardScreen> createState() =>
      _SupervisorDashboardScreenState();
}

class _SupervisorDashboardScreenState extends State<SupervisorDashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<Map<String, dynamic>> _pendingRegistrations = [];
  List<Map<String, dynamic>> _incidents = [];

  bool _isLoading = true;
  String? _errorMessage;

  String get _email => (widget.user['email'] ?? '').toString();

  String get _fullName =>
      (widget.user['full_name'] ?? widget.user['name'] ?? 'Supervisor')
          .toString();

  String get _profilePhotoUrl =>
      (widget.user['profile_photo_url'] ?? '').toString();

  String get _initial {
    final name = _fullName.trim();

    return name.isEmpty ? 'S' : name[0].toUpperCase();
  }

  int get _pendingCount {
    return _pendingRegistrations.length;
  }

  int get _incidentCount {
    return _incidents.length;
  }

  int get _forwardedCount {
    return _incidents
        .where(
          (incident) =>
              (incident['status'] ?? '').toString().toUpperCase() ==
              'FORWARDED',
        )
        .length;
  }

  int get _readyReportCount {
    return _incidents
        .where(
          (incident) =>
              (incident['status'] ?? '').toString().toUpperCase() ==
              'REPORT_SUBMITTED',
        )
        .length;
  }

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final registrations = await ApiService.instance.getPendingRegistrations();
      final incidents = await ApiService.instance.getSupervisorIncidents();

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingRegistrations = registrations;
        _incidents = incidents;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not load dashboard data. Please try again.';

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });
    }
  }

  Future<void> _openRegistrationRequests() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RegistrationRequestsScreen(),
      ),
    );

    await _loadDashboardData();
  }

  Future<void> _openIncidents() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SupervisorIncidentsScreen(),
      ),
    );

    await _loadDashboardData();
  }

  Future<void> _openReadyReports() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SupervisorReadyReportsScreen(),
      ),
    );

    await _loadDashboardData();
  }

  Future<void> _openGuardManagement() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const GuardManagementScreen(),
      ),
    );

    await _loadDashboardData();
  }

  Future<void> _openMessages() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MessagesScreen(),
      ),
    );

    await _loadDashboardData();
  }

  void _closeDrawerAnd(VoidCallback action) {
    Navigator.of(context).pop();
    Future<void>.delayed(
      const Duration(milliseconds: 180),
      action,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF3F9FE),
      drawer: _SupervisorDrawer(
        fullName: _fullName,
        email: _email,
        profilePhotoUrl: _profilePhotoUrl,
        initial: _initial,
        pendingCount: _pendingCount,
        incidentCount: _incidentCount,
        readyReportCount: _readyReportCount,
        onDashboard: () => _closeDrawerAnd(() {}),
        onRegistrations: () => _closeDrawerAnd(_openRegistrationRequests),
        onIncidents: () => _closeDrawerAnd(_openIncidents),
        onReadyReports: () => _closeDrawerAnd(_openReadyReports),
        onGuardManagement: () => _closeDrawerAnd(_openGuardManagement),
        onMessages: () => _closeDrawerAnd(_openMessages),
      ),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Open menu',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          icon: const Icon(Icons.menu_rounded),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 88,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.55),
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
                    'Supervisor Console',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    _fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.8),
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
                Color(0xFF0D47A1),
                Color(0xFF1E88E5),
                Color(0xFF42A5F5),
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -34,
                top: -46,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
              Positioned(
                left: 100,
                bottom: -62,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: _isLoading ? null : _loadDashboardData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Messages',
            onPressed: _openMessages,
            icon: const Icon(Icons.forum_outlined),
          ),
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
            constraints: const BoxConstraints(maxWidth: 1000),
            child: RefreshIndicator(
              color: dashboardBlue,
              onRefresh: _loadDashboardData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  DashboardWelcome(
                    role: 'SUPERVISOR',
                    title: 'Manage guards and incidents.',
                    subtitle:
                        'Review registration requests, manage guard zones, '
                        'forward cases to Forensics, and conclude submitted reports.',
                    email: _email,
                    fullName: _fullName,
                    profilePhotoUrl: _profilePhotoUrl,
                    icon: Icons.shield_rounded,
                  ),
                  const SizedBox(height: 24),
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(
                          color: dashboardBlue,
                        ),
                      ),
                    )
                  else if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFE3EDF5),
                        ),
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
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF37474F),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _loadDashboardData,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: _SupervisorStatCard(
                            icon: Icons.person_add_alt_1_rounded,
                            title: 'Pending requests',
                            value: '$_pendingCount',
                            color: const Color(0xFFEF6C00),
                            onTap: _openRegistrationRequests,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SupervisorStatCard(
                            icon: Icons.report_problem_rounded,
                            title: 'Incidents',
                            value: '$_incidentCount',
                            color: const Color(0xFFEF5350),
                            onTap: _openIncidents,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _SupervisorStatCard(
                            icon: Icons.forward_to_inbox_rounded,
                            title: 'With forensics',
                            value: '$_forwardedCount',
                            color: dashboardBlue,
                            onTap: _openIncidents,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SupervisorStatCard(
                            icon: Icons.fact_check_outlined,
                            title: 'Ready reports',
                            value: '$_readyReportCount',
                            color: const Color(0xFF0D9488),
                            onTap: _openReadyReports,
                          ),
                        ),
                      ],
                    ),
                    if (_readyReportCount > 0) ...[
                      const SizedBox(height: 14),
                      _ReadyReportBanner(
                        count: _readyReportCount,
                        onTap: _openReadyReports,
                      ),
                    ],
                  ],
                  const SizedBox(height: 28),
                  const Text(
                    'Supervisor tools',
                    style: TextStyle(
                      color: dashboardInk,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Manage registrations, incidents, guard zones, and reports.',
                    style: TextStyle(color: dashboardMuted),
                  ),
                  const SizedBox(height: 18),
                  DashboardFeatureGrid(
                    children: [
                      DashboardFeatureCard(
                        title: 'Registration Requests',
                        description:
                            'Review and approve or reject new guard registrations.',
                        icon: Icons.how_to_reg_rounded,
                        iconColor: const Color(0xFFEF6C00),
                        iconBackground: const Color(0xFFFFF3E0),
                        onTap: _openRegistrationRequests,
                      ),
                      DashboardFeatureCard(
                        title: 'Incident Reports',
                        description:
                            'Review reports, request evidence, and forward cases to Forensics.',
                        icon: Icons.report_problem_rounded,
                        iconColor: const Color(0xFFEF5350),
                        iconBackground: const Color(0xFFFFEBEE),
                        onTap: _openIncidents,
                      ),
                      DashboardFeatureCard(
                        title: 'Ready Reports',
                        description:
                            'Read submitted forensic reports and record the final conclusion.',
                        icon: Icons.fact_check_outlined,
                        iconColor: const Color(0xFF0D9488),
                        iconBackground: const Color(0xFFE0F2F1),
                        onTap: _openReadyReports,
                      ),
                      DashboardFeatureCard(
                        title: 'Guard Management',
                        description:
                            'View guards and change their assigned zones.',
                        icon: Icons.shield_rounded,
                        iconColor: dashboardBlue,
                        iconBackground: const Color(0xFFE3F2FD),
                        onTap: _openGuardManagement,
                      ),
                      DashboardFeatureCard(
                        title: 'Forensic & Admin Chat',
                        description:
                            'Send direct messages to Forensic Officers, Admin, and guards.',
                        icon: Icons.forum_outlined,
                        iconColor: const Color(0xFF7B1FA2),
                        iconBackground: const Color(0xFFF3E5F5),
                        onTap: _openMessages,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SupervisorDrawer extends StatelessWidget {
  const _SupervisorDrawer({
    required this.fullName,
    required this.email,
    required this.profilePhotoUrl,
    required this.initial,
    required this.pendingCount,
    required this.incidentCount,
    required this.readyReportCount,
    required this.onDashboard,
    required this.onRegistrations,
    required this.onIncidents,
    required this.onReadyReports,
    required this.onGuardManagement,
    required this.onMessages,
  });

  final String fullName;
  final String email;
  final String profilePhotoUrl;
  final String initial;
  final int pendingCount;
  final int incidentCount;
  final int readyReportCount;
  final VoidCallback onDashboard;
  final VoidCallback onRegistrations;
  final VoidCallback onIncidents;
  final VoidCallback onReadyReports;
  final VoidCallback onGuardManagement;
  final VoidCallback onMessages;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFFF6FAFE),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0D47A1),
                    Color(0xFF1E88E5),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white,
                        backgroundImage: profilePhotoUrl.isEmpty
                            ? null
                            : NetworkImage(
                                profilePhotoUrl.startsWith('http')
                                    ? profilePhotoUrl
                                    : '${ApiService.baseUrl}$profilePhotoUrl',
                              ),
                        child: profilePhotoUrl.isEmpty
                            ? Text(
                                initial,
                                style: const TextStyle(
                                  color: Color(0xFF0D47A1),
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'SUPERVISOR',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                children: [
                  _DrawerItem(
                    icon: Icons.dashboard_outlined,
                    title: 'Dashboard',
                    onTap: onDashboard,
                  ),
                  _DrawerItem(
                    icon: Icons.how_to_reg_rounded,
                    title: 'Registration Requests',
                    badge: pendingCount,
                    onTap: onRegistrations,
                  ),
                  _DrawerItem(
                    icon: Icons.report_problem_outlined,
                    title: 'Incident Reports',
                    badge: incidentCount,
                    onTap: onIncidents,
                  ),
                  _DrawerItem(
                    icon: Icons.fact_check_outlined,
                    title: 'Ready Reports',
                    badge: readyReportCount,
                    onTap: onReadyReports,
                  ),
                  _DrawerItem(
                    icon: Icons.shield_outlined,
                    title: 'Guard Management',
                    onTap: onGuardManagement,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Divider(height: 1),
                  ),
                  _DrawerItem(
                    icon: Icons.forum_outlined,
                    title: 'Forensic & Admin Chat',
                    subtitle: 'Message Forensics, Admin, and guards',
                    accent: const Color(0xFF7B1FA2),
                    onTap: onMessages,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
              child: _DrawerItem(
                icon: Icons.logout_rounded,
                title: 'Log out',
                accent: const Color(0xFFDC2626),
                onTap: () => logoutFromDashboard(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.badge = 0,
    this.accent = const Color(0xFF0D47A1),
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final int badge;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFF263238),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            color: Color(0xFF78909C),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$badge',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadyReportBanner extends StatelessWidget {
  const _ReadyReportBanner({
    required this.count,
    required this.onTap,
  });

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0D9488).withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.assignment_turned_in_outlined,
                  color: Color(0xFF0D9488),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count == 1
                          ? '1 report is ready'
                          : '$count reports are ready',
                      style: const TextStyle(
                        color: Color(0xFF0F766E),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Review the forensic findings and record the final conclusion.',
                      style: TextStyle(
                        color: Color(0xFF546E7A),
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF0D9488),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupervisorStatCard extends StatelessWidget {
  const _SupervisorStatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: color.withValues(alpha: 0.1),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      icon,
                      color: color,
                      size: 21,
                    ),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_outward_rounded,
                      color: color.withValues(alpha: 0.55),
                      size: 17,
                    ),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                value,
                style: TextStyle(
                  fontSize: 27,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF78909C),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
