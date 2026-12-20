import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key});

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  final List<Map<String, dynamic>> _logs = [];

  static const int _pageSize = 30;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  String? _selectedAction;
  int _page = 1;
  int _total = 0;

  static const List<(String, String)> _actionOptions = [
    ('', 'All actions'),
    ('USER_SUSPENDED', 'User suspended'),
    ('USER_ACTIVATED', 'User activated'),
    ('USER_DELETED', 'User deleted'),
    ('USER_ROLE_CHANGED', 'Role changed'),
    ('SUPERVISOR_CREATED', 'Supervisor created'),
    ('FORENSIC_OFFICER_CREATED', 'Forensic officer created'),
    ('GUARD_APPROVED', 'Guard approved'),
    ('GUARD_REJECTED', 'Guard rejected'),
    ('INCIDENT_REVIEWED', 'Incident reviewed'),
    ('INCIDENT_FORWARDED', 'Incident forwarded'),
    ('FORENSIC_REPORT_SUBMITTED', 'Forensic report submitted'),
    ('RECOVERY_REQUESTED', 'Recovery requested'),
    ('RECOVERY_APPROVED', 'Recovery approved'),
    ('RECOVERY_REJECTED', 'Recovery rejected'),
  ];

  @override
  void initState() {
    super.initState();
    _loadLogs(reset: true);
  }

  Future<void> _loadLogs({required bool reset}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _page = 1;
      });
    } else {
      if (_isLoadingMore || _logs.length >= _total) {
        return;
      }

      setState(() => _isLoadingMore = true);
    }

    try {
      final result = await ApiService.instance.getAuditLogs(
        action: _selectedAction,
        page: reset ? 1 : _page + 1,
        pageSize: _pageSize,
      );

      if (!mounted) {
        return;
      }

      final rawItems = result['items'];
      final items = rawItems is List
          ? rawItems
              .whereType<Map>()
              .map<Map<String, dynamic>>(
                (item) => Map<String, dynamic>.from(item),
              )
              .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        if (reset) {
          _logs.clear();
          _page = 1;
        } else {
          _page += 1;
        }

        _logs.addAll(items);
        _total = result['total'] is int ? result['total'] as int : _logs.length;

        _isLoading = false;
        _isLoadingMore = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not load audit logs.';
      });

      if (!reset) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Could not load more logs.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _refresh() {
    return _loadLogs(reset: true);
  }

  void _onActionChanged(String? value) {
    setState(() => _selectedAction = value);

    _loadLogs(reset: true);
  }

  void _openDetails(Map<String, dynamic> log) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final createdAt =
            DateTime.tryParse((log['created_at'] ?? '').toString())?.toLocal();

        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          expand: false,
          builder: (context, controller) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF3F9FE),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
              ),
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFB0BEC5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.policy_outlined,
                          color: Color(0xFF1565C0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _actionLabel(log),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _DetailRow(
                    label: 'Actor',
                    value: (log['actor_name'] ?? 'Unknown').toString(),
                  ),
                  _DetailRow(
                    label: 'Actor role',
                    value: (log['actor_role'] ?? 'UNKNOWN').toString(),
                  ),
                  _DetailRow(
                    label: 'Action',
                    value: (log['action'] ?? 'UNKNOWN').toString(),
                  ),
                  _DetailRow(
                    label: 'Entity type',
                    value: (log['entity_type'] ?? 'N/A').toString(),
                  ),
                  _DetailRow(
                    label: 'Entity ID',
                    value: (log['entity_id'] ?? 'N/A').toString(),
                  ),
                  _DetailRow(
                    label: 'Description',
                    value: (log['description'] ?? 'No description').toString(),
                  ),
                  if (createdAt != null)
                    _DetailRow(
                      label: 'Recorded',
                      value: _formatDate(createdAt),
                    ),
                  if ((log['metadata'] ?? '').toString().isNotEmpty)
                    _DetailRow(
                      label: 'Metadata',
                      value: log['metadata'].toString(),
                    ),
                  const SizedBox(height: 30),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F9FE),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF0D47A1),
        title: const Text(
          'Audit Log',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0D47A1),
                      Color(0xFF1E88E5),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'System activity',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Read-only record of sensitive actions.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        Text(
                          '$_total',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'events',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedAction ?? '',
                decoration: InputDecoration(
                  labelText: 'Filter by action',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: _actionOptions
                    .map(
                      (entry) => DropdownMenuItem<String>(
                        value: entry.$1,
                        child: Text(entry.$2),
                      ),
                    )
                    .toList(),
                onChanged: _isLoading ? null : _onActionChanged,
              ),
              const SizedBox(height: 16),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 44,
                        color: colors.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _loadLogs(reset: true),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (_logs.isEmpty)
                Container(
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.history_toggle_off_rounded,
                        size: 46,
                        color: Color(0xFF90A4AE),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No audit events yet',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Suspending a user or changing a role will '
                        'record an event here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF78909C)),
                      ),
                    ],
                  ),
                )
              else ...[
                ..._logs.map(
                  (log) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AuditLogCard(
                      log: log,
                      onTap: () => _openDetails(log),
                    ),
                  ),
                ),
                if (_logs.length < _total)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      onPressed:
                          _isLoadingMore ? null : () => _loadLogs(reset: false),
                      icon: _isLoadingMore
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.expand_more_rounded),
                      label: Text(
                        _isLoadingMore ? 'Loading...' : 'Load more',
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _actionLabel(Map<String, dynamic> log) {
    final action = (log['action'] ?? '').toString();
    final description = (log['description'] ?? '').toString();

    if (description.isNotEmpty) {
      return description;
    }

    return action
        .toLowerCase()
        .split('_')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}

class _AuditLogCard extends StatelessWidget {
  const _AuditLogCard({
    required this.log,
    required this.onTap,
  });

  final Map<String, dynamic> log;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final createdAt =
        DateTime.tryParse((log['created_at'] ?? '').toString())?.toLocal();

    final action = (log['action'] ?? 'UNKNOWN').toString();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _actionColor(action).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _actionIcon(action),
                  color: _actionColor(action),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (log['description'] ??
                              (log['action'] ?? 'Event').toString())
                          .toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF263238),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${(log['actor_name'] ?? 'Unknown').toString()} • '
                      '${(log['actor_role'] ?? '').toString()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF78909C),
                      ),
                    ),
                    if (createdAt != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        _formatDate(createdAt),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF90A4AE),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFB0BEC5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF78909C),
            ),
          ),
          const SizedBox(height: 5),
          SelectableText(
            value,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Color(0xFF263238),
            ),
          ),
        ],
      ),
    );
  }
}

Color _actionColor(String action) {
  if (action.contains('DELETED')) {
    return const Color(0xFFDC2626);
  }

  if (action.contains('SUSPENDED')) {
    return const Color(0xFFEA580C);
  }

  if (action.contains('CREATED') ||
      action.contains('APPROVED') ||
      action.contains('ACTIVATED')) {
    return const Color(0xFF16A34A);
  }

  if (action.contains('ROLE')) {
    return const Color(0xFF7B1FA2);
  }

  return const Color(0xFF1565C0);
}

IconData _actionIcon(String action) {
  if (action.contains('DELETED')) {
    return Icons.delete_outline_rounded;
  }

  if (action.contains('SUSPENDED')) {
    return Icons.block_rounded;
  }

  if (action.contains('ACTIVATED')) {
    return Icons.play_circle_outline_rounded;
  }

  if (action.contains('ROLE')) {
    return Icons.manage_accounts_outlined;
  }

  if (action.contains('CREATED')) {
    return Icons.person_add_alt_1_rounded;
  }

  return Icons.policy_outlined;
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';

  return '${date.day} ${months[date.month - 1]} ${date.year}, '
      '$hour:$minute $period';
}
