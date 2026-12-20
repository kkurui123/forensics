import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../widgets/dashboard_components.dart';
import 'forensic_incidents_screen.dart';
import 'messages_screen.dart';

class ForensicDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const ForensicDashboardScreen({super.key, required this.user});

  @override
  State<ForensicDashboardScreen> createState() =>
      _ForensicDashboardScreenState();
}

class _ForensicDashboardScreenState extends State<ForensicDashboardScreen> {
  List<Map<String, dynamic>> _incidents = [];

  bool _isLoading = true;
  String? _errorMessage;

  String get _email => (widget.user['email'] ?? '').toString();

  String get _fullName =>
      (widget.user['full_name'] ?? widget.user['name'] ?? 'Forensic Officer')
          .toString();

  String get _profilePhotoUrl =>
      (widget.user['profile_photo_url'] ?? '').toString();

  String get _initial {
    final name = _fullName.trim();

    return name.isEmpty ? 'F' : name[0].toUpperCase();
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

  int get _investigatingCount {
    return _incidents
        .where(
          (incident) =>
              (incident['status'] ?? '').toString().toUpperCase() ==
              'INVESTIGATING',
        )
        .length;
  }

  int get _closedCount {
    return _incidents
        .where(
          (incident) =>
              (incident['status'] ?? '').toString().toUpperCase() == 'CLOSED',
        )
        .length;
  }

  @override
  void initState() {
    super.initState();
    _loadIncidents();
  }

  Future<void> _loadIncidents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final incidents = await ApiService.instance.getForensicIncidents();

      if (!mounted) {
        return;
      }

      setState(() {
        _incidents = incidents;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not load assigned incidents. Please try again.';

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });
    }
  }

  void _openIncidents() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ForensicIncidentsScreen(),
      ),
    );
  }

  void _openMessages() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MessagesScreen(),
      ),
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
        toolbarHeight: 88,
        title: Row(
          children: [
            CircleAvatar(
              radius: 22,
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Forensic Console',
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
            constraints: const BoxConstraints(maxWidth: 1000),
            child: RefreshIndicator(
              color: dashboardBlue,
              onRefresh: _loadIncidents,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  DashboardWelcome(
                    role: 'FORENSIC_OFFICER',
                    title: 'Investigate. Classify. Report.',
                    subtitle: 'Review assigned incidents, classify cases, '
                        'write investigation notes, and generate reports.',
                    email: _email,
                    fullName: _fullName,
                    profilePhotoUrl: _profilePhotoUrl,
                    icon: Icons.search_rounded,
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
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFFEF5350),
                            size: 40,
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
                            onPressed: _loadIncidents,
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
                          child: _ForensicStatCard(
                            icon: Icons.forward_to_inbox_rounded,
                            title: 'New cases',
                            value: '$_forwardedCount',
                            color: const Color(0xFFEF6C00),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ForensicStatCard(
                            icon: Icons.search_rounded,
                            title: 'Investigating',
                            value: '$_investigatingCount',
                            color: dashboardBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ForensicStatCard(
                            icon: Icons.task_alt_rounded,
                            title: 'Closed cases',
                            value: '$_closedCount',
                            color: const Color(0xFF2E7D32),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ForensicStatCard(
                            icon: Icons.folder_open_rounded,
                            title: 'Total cases',
                            value: '${_incidents.length}',
                            color: const Color(0xFF5E35B1),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 28),
                  const Text(
                    'Forensic tools',
                    style: TextStyle(
                      color: dashboardInk,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Review assigned incidents and complete investigations.',
                    style: TextStyle(color: dashboardMuted),
                  ),
                  const SizedBox(height: 18),
                  DashboardFeatureGrid(
                    children: [
                      DashboardFeatureCard(
                        title: 'Assigned Incidents',
                        description:
                            'Review incidents forwarded by supervisors, '
                            'classify cases, and submit reports.',
                        icon: Icons.folder_shared_rounded,
                        iconColor: const Color(0xFFEF5350),
                        iconBackground: const Color(0xFFFFEBEE),
                        onTap: _openIncidents,
                      ),
                      DashboardFeatureCard(
                        title: 'Messages',
                        description:
                            'Message supervisors and administrators about '
                            'incident investigations.',
                        icon: Icons.chat_bubble_outline_rounded,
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

class _ForensicStatCard extends StatelessWidget {
  const _ForensicStatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: color,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF78909C),
            ),
          ),
        ],
      ),
    );
  }
}
