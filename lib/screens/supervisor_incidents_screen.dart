import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'supervisor_forward_incident_screen.dart';

class SupervisorIncidentsScreen extends StatefulWidget {
  const SupervisorIncidentsScreen({super.key});

  @override
  State<SupervisorIncidentsScreen> createState() =>
      _SupervisorIncidentsScreenState();
}

enum _DateFilter { all, today, week, month }

enum _SortOrder { newest, oldest }

class _SupervisorIncidentsScreenState extends State<SupervisorIncidentsScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _incidents = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _search = '';
  String? _selectedStatus;
  _DateFilter _dateFilter = _DateFilter.all;
  _SortOrder _sortOrder = _SortOrder.newest;

  static const List<String> _statusFilters = [
    'REPORTED',
    'UNDER_REVIEW',
    'EVIDENCE_REQUESTED',
    'EVIDENCE_RECEIVED',
    'FORWARDED',
    'REPORT_SUBMITTED',
    'FURTHER_INVESTIGATION',
    'CLOSED',
    'ESCALATED',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadIncidents();
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _search = _searchController.text.trim().toLowerCase();
    });
  }

  Future<void> _loadIncidents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final incidents = await ApiService.instance.getSupervisorIncidents();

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

      final message =
          error is ApiException ? error.message : 'Could not load incidents.';

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });
    }
  }

  DateTime? _createdAt(Map<String, dynamic> incident) {
    final raw = incident['created_at']?.toString();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw)?.toLocal();
  }

  List<Map<String, dynamic>> get _visibleIncidents {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);

    final filtered = _incidents.where((incident) {
      final status = (incident['status'] ?? '').toString().toUpperCase();

      if (_selectedStatus != null && status != _selectedStatus) {
        return false;
      }

      final createdAt = _createdAt(incident);

      if (_dateFilter != _DateFilter.all) {
        if (createdAt == null) {
          return false;
        }

        if (_dateFilter == _DateFilter.today &&
            createdAt.isBefore(startOfToday)) {
          return false;
        }

        if (_dateFilter == _DateFilter.week &&
            createdAt.isBefore(now.subtract(const Duration(days: 7)))) {
          return false;
        }

        if (_dateFilter == _DateFilter.month &&
            createdAt.isBefore(now.subtract(const Duration(days: 30)))) {
          return false;
        }
      }

      if (_search.isEmpty) {
        return true;
      }

      final searchable = [
        incident['id'],
        incident['report_type'],
        incident['reason'],
        incident['status'],
        incident['forensic_classification'],
      ].whereType<Object>().join(' ').toLowerCase();

      return searchable.contains(_search);
    }).toList();

    filtered.sort((a, b) {
      final aDate = _createdAt(a);
      final bDate = _createdAt(b);

      if (aDate == null && bDate == null) {
        return 0;
      }
      if (aDate == null) {
        return 1;
      }
      if (bDate == null) {
        return -1;
      }

      return _sortOrder == _SortOrder.newest
          ? bDate.compareTo(aDate)
          : aDate.compareTo(bDate);
    });

    return filtered;
  }

  int _countForStatus(String status) {
    return _incidents
        .where((incident) =>
            (incident['status'] ?? '').toString().toUpperCase() == status)
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final incidents = _visibleIncidents;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colors.surface,
        title: const Text(
          'Incident Reports',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadIncidents,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _HeaderCard(
                  total: _incidents.length,
                  visible: incidents.length,
                  reported: _countForStatus('REPORTED'),
                  underReview: _countForStatus('UNDER_REVIEW'),
                  forwarded: _countForStatus('FORWARDED'),
                  onRefresh: _loadIncidents,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search by title, status, or report type',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  FocusScope.of(context).unfocus();
                                },
                              ),
                        filled: true,
                        fillColor: colors.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: colors.primary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Filter by status',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_selectedStatus != null)
                          TextButton(
                            onPressed: () {
                              setState(() => _selectedStatus = null);
                            },
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _StatusFilterChip(
                            label: 'All',
                            count: _incidents.length,
                            selected: _selectedStatus == null,
                            onTap: () {
                              setState(() => _selectedStatus = null);
                            },
                          ),
                          for (final status in _statusFilters)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _StatusFilterChip(
                                label: _statusLabel(status),
                                count: _countForStatus(status),
                                selected: _selectedStatus == status,
                                onTap: () {
                                  setState(() {
                                    _selectedStatus = _selectedStatus == status
                                        ? null
                                        : status;
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Date reported',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        PopupMenuButton<_SortOrder>(
                          initialValue: _sortOrder,
                          tooltip: 'Change sort order',
                          onSelected: (value) {
                            setState(() => _sortOrder = value);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: _SortOrder.newest,
                              child: Text('Newest first'),
                            ),
                            PopupMenuItem(
                              value: _SortOrder.oldest,
                              child: Text('Oldest first'),
                            ),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _sortOrder == _SortOrder.newest
                                    ? Icons.south_rounded
                                    : Icons.north_rounded,
                                size: 18,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _sortOrder == _SortOrder.newest
                                    ? 'Newest'
                                    : 'Oldest',
                                style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _DateFilterChip(
                          label: 'All time',
                          selected: _dateFilter == _DateFilter.all,
                          onTap: () {
                            setState(() => _dateFilter = _DateFilter.all);
                          },
                        ),
                        _DateFilterChip(
                          label: 'Today',
                          selected: _dateFilter == _DateFilter.today,
                          onTap: () {
                            setState(() => _dateFilter = _DateFilter.today);
                          },
                        ),
                        _DateFilterChip(
                          label: 'Last 7 days',
                          selected: _dateFilter == _DateFilter.week,
                          onTap: () {
                            setState(() => _dateFilter = _DateFilter.week);
                          },
                        ),
                        _DateFilterChip(
                          label: 'Last 30 days',
                          selected: _dateFilter == _DateFilter.month,
                          onTap: () {
                            setState(() => _dateFilter = _DateFilter.month);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          '${incidents.length} ${incidents.length == 1 ? 'incident' : 'incidents'}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _sortOrder == _SortOrder.newest
                              ? 'Latest first'
                              : 'Earliest first',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _ErrorState(
                  message: _errorMessage!,
                  onRetry: _loadIncidents,
                ),
              )
            else if (incidents.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(
                  hasFilters: _search.isNotEmpty ||
                      _selectedStatus != null ||
                      _dateFilter != _DateFilter.all,
                  onClearFilters: () {
                    _searchController.clear();
                    setState(() {
                      _selectedStatus = null;
                      _dateFilter = _DateFilter.all;
                    });
                  },
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                sliver: SliverList.separated(
                  itemCount: incidents.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final incident = incidents[index];
                    return _IncidentCard(
                      incident: incident,
                      createdAt: _createdAt(incident),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SupervisorForwardIncidentScreen(
                              incident: incident,
                            ),
                          ),
                        );

                        await _loadIncidents();
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.total,
    required this.visible,
    required this.reported,
    required this.underReview,
    required this.forwarded,
    required this.onRefresh,
  });

  final int total;
  final int visible;
  final int reported;
  final int underReview;
  final int forwarded;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            colors.primary.withOpacity(0.82),
            colors.tertiary,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withOpacity(0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Incident command',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Review, request evidence, and forward cases',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.82),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh incidents',
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _HeaderMetric(
                value: '$total',
                label: 'All cases',
                icon: Icons.folder_copy_outlined,
              ),
              const SizedBox(width: 10),
              _HeaderMetric(
                value: '$reported',
                label: 'New',
                icon: Icons.fiber_new_rounded,
              ),
              const SizedBox(width: 10),
              _HeaderMetric(
                value: '$underReview',
                label: 'Review',
                icon: Icons.fact_check_outlined,
              ),
              const SizedBox(width: 10),
              _HeaderMetric(
                value: '$forwarded',
                label: 'Forensics',
                icon: Icons.science_outlined,
              ),
            ],
          ),
          if (visible != total) ...[
            const SizedBox(height: 12),
            Text(
              'Showing $visible of $total cases',
              style: TextStyle(
                color: Colors.white.withOpacity(0.82),
                fontSize: 12.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.13),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withOpacity(0.78),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected ? colors.primary : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? colors.onPrimary.withOpacity(0.18)
                    : colors.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateFilterChip extends StatelessWidget {
  const _DateFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? colors.onPrimary : colors.onSurfaceVariant,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: colors.primary,
      backgroundColor: colors.surfaceContainerHighest,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({
    required this.incident,
    required this.createdAt,
    required this.onTap,
  });

  final Map<String, dynamic> incident;
  final DateTime? createdAt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = (incident['status'] ?? 'REPORTED').toString().toUpperCase();
    final style = _styleForStatus(status, colors);
    final priority = _priorityOf(incident);
    final title = _titleOf(incident);
    final location = _locationOf(incident);
    final details = _detailsOf(incident);
    final isClosed = {'CLOSED', 'REJECTED', 'ESCALATED'}.contains(status);

    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.outlineVariant.withOpacity(0.45)),
          ),
          child: Column(
            children: [
              Container(
                height: 5,
                decoration: BoxDecoration(
                  color: style.color,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: style.color.withOpacity(0.11),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(style.icon, color: style.color, size: 22),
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
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'INC-${incident['id'].toString().split('-').first.toUpperCase()}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  letterSpacing: 0.3,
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
                            color: style.color.withOpacity(0.11),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            style.label,
                            style: TextStyle(
                              color: style.color,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _InfoPill(
                          icon: priority.icon,
                          label: priority.label,
                          color: priority.color,
                        ),
                        if (location.isNotEmpty)
                          _InfoPill(
                            icon: Icons.place_outlined,
                            label: location,
                            color: colors.onSurfaceVariant,
                          ),
                        _InfoPill(
                          icon: Icons.schedule_rounded,
                          label: _formatDateTime(createdAt),
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        details,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Divider(color: colors.outlineVariant.withOpacity(0.5)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          isClosed
                              ? Icons.lock_outline_rounded
                              : Icons.arrow_forward_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isClosed ? 'View final case' : 'Open incident',
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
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

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 210),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasFilters,
    required this.onClearFilters,
  });

  final bool hasFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasFilters ? Icons.filter_alt_off_rounded : Icons.inbox_rounded,
                size: 36,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              hasFilters ? 'No matching incidents' : 'No incidents yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              hasFilters
                  ? 'Try changing the status, date, or search filters.'
                  : 'Reported incidents will appear here for review.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            if (hasFilters) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: colors.error),
            const SizedBox(height: 14),
            Text(
              'Could not load incidents',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusStyle {
  const _StatusStyle({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;
}

_StatusStyle _styleForStatus(String status, ColorScheme colors) {
  switch (status) {
    case 'REPORTED':
      return _StatusStyle(
        label: 'Reported',
        color: const Color(0xFF2563EB),
        icon: Icons.campaign_outlined,
      );
    case 'UNDER_REVIEW':
      return _StatusStyle(
        label: 'Under review',
        color: const Color(0xFF7C3AED),
        icon: Icons.fact_check_outlined,
      );
    case 'EVIDENCE_REQUESTED':
      return _StatusStyle(
        label: 'Evidence needed',
        color: const Color(0xFFD97706),
        icon: Icons.attach_file_rounded,
      );
    case 'EVIDENCE_RECEIVED':
      return _StatusStyle(
        label: 'Evidence received',
        color: const Color(0xFF0891B2),
        icon: Icons.inventory_2_outlined,
      );
    case 'FORWARDED':
      return _StatusStyle(
        label: 'With forensics',
        color: const Color(0xFF4F46E5),
        icon: Icons.science_outlined,
      );
    case 'REPORT_SUBMITTED':
      return _StatusStyle(
        label: 'Report ready',
        color: const Color(0xFF0D9488),
        icon: Icons.description_outlined,
      );
    case 'FURTHER_INVESTIGATION':
      return _StatusStyle(
        label: 'More investigation',
        color: const Color(0xFFEA580C),
        icon: Icons.manage_search_rounded,
      );
    case 'CLOSED':
      return _StatusStyle(
        label: 'Closed',
        color: const Color(0xFF16A34A),
        icon: Icons.check_circle_outline_rounded,
      );
    case 'ESCALATED':
      return _StatusStyle(
        label: 'Escalated',
        color: const Color(0xFFDC2626),
        icon: Icons.priority_high_rounded,
      );
    case 'REJECTED':
      return _StatusStyle(
        label: 'Rejected',
        color: const Color(0xFFB91C1C),
        icon: Icons.cancel_outlined,
      );
    default:
      return _StatusStyle(
        label: _statusLabel(status),
        color: colors.primary,
        icon: Icons.report_outlined,
      );
  }
}

_StatusStyle _priorityOf(Map<String, dynamic> incident) {
  final reason = (incident['reason'] ?? '').toString();
  final match =
      RegExp(r'Priority:\s*(.+)', caseSensitive: false).firstMatch(reason);
  final value = match?.group(1)?.trim().toUpperCase() ?? 'NORMAL';

  if (value.contains('CRITICAL') || value.contains('URGENT')) {
    return const _StatusStyle(
      label: 'Critical priority',
      color: Color(0xFFDC2626),
      icon: Icons.warning_amber_rounded,
    );
  }

  if (value.contains('HIGH')) {
    return const _StatusStyle(
      label: 'High priority',
      color: Color(0xFFEA580C),
      icon: Icons.arrow_upward_rounded,
    );
  }

  if (value.contains('LOW')) {
    return const _StatusStyle(
      label: 'Low priority',
      color: Color(0xFF16A34A),
      icon: Icons.arrow_downward_rounded,
    );
  }

  return const _StatusStyle(
    label: 'Normal priority',
    color: Color(0xFF64748B),
    icon: Icons.remove_rounded,
  );
}

String _titleOf(Map<String, dynamic> incident) {
  final reason = (incident['reason'] ?? '').toString();
  final match =
      RegExp(r'Title:\s*(.+)', caseSensitive: false).firstMatch(reason);

  if (match != null) {
    return match.group(1)!.trim();
  }

  return _statusLabel((incident['report_type'] ?? 'Incident').toString());
}

String _locationOf(Map<String, dynamic> incident) {
  final reason = (incident['reason'] ?? '').toString();
  final match =
      RegExp(r'Location:\s*(.+)', caseSensitive: false).firstMatch(reason);

  return match?.group(1)?.trim() ?? '';
}

String _detailsOf(Map<String, dynamic> incident) {
  final reason = (incident['reason'] ?? '').toString();
  final match =
      RegExp(r'Details:\s*([\s\S]+)', caseSensitive: false).firstMatch(reason);

  return match?.group(1)?.trim() ?? '';
}

String _statusLabel(String value) {
  if (value.isEmpty) {
    return 'Unknown';
  }

  return value
      .toLowerCase()
      .split('_')
      .map((word) => word.isEmpty
          ? word
          : '${word.substring(0, 1).toUpperCase()}${word.substring(1)}')
      .join(' ');
}

String _formatDateTime(DateTime? date) {
  if (date == null) {
    return 'Date unavailable';
  }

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

  final hour = date.hour == 0
      ? 12
      : date.hour > 12
          ? date.hour - 12
          : date.hour;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';

  return '${months[date.month - 1]} ${date.day}, ${date.year} · $hour:$minute $period';
}
