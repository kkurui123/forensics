import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

enum _ReportFilter { ready, closed, further }

extension _ReportFilterInfo on _ReportFilter {
  String get label {
    switch (this) {
      case _ReportFilter.ready:
        return 'Ready';
      case _ReportFilter.closed:
        return 'Closed';
      case _ReportFilter.further:
        return 'Further';
    }
  }

  String get title {
    switch (this) {
      case _ReportFilter.ready:
        return 'Ready reports';
      case _ReportFilter.closed:
        return 'Closed reports';
      case _ReportFilter.further:
        return 'Further investigations';
    }
  }

  String get description {
    switch (this) {
      case _ReportFilter.ready:
        return 'Forensic reports waiting for your final conclusion.';
      case _ReportFilter.closed:
        return 'Cases you have reviewed and closed.';
      case _ReportFilter.further:
        return 'Cases returned to Forensics for more work.';
    }
  }

  String get badge {
    switch (this) {
      case _ReportFilter.ready:
        return 'READY';
      case _ReportFilter.closed:
        return 'CLOSED';
      case _ReportFilter.further:
        return 'FURTHER';
    }
  }

  Color get accent {
    switch (this) {
      case _ReportFilter.ready:
        return const Color(0xFF0D9488);
      case _ReportFilter.closed:
        return const Color(0xFF16A34A);
      case _ReportFilter.further:
        return const Color(0xFFEA580C);
    }
  }

  IconData get icon {
    switch (this) {
      case _ReportFilter.ready:
        return Icons.fact_check_outlined;
      case _ReportFilter.closed:
        return Icons.task_alt_rounded;
      case _ReportFilter.further:
        return Icons.manage_search_rounded;
    }
  }
}

class SupervisorReadyReportsScreen extends StatefulWidget {
  const SupervisorReadyReportsScreen({super.key});

  @override
  State<SupervisorReadyReportsScreen> createState() =>
      _SupervisorReadyReportsScreenState();
}

class _SupervisorReadyReportsScreenState
    extends State<SupervisorReadyReportsScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _allIncidents = [];
  List<Map<String, dynamic>> _filteredReports = [];

  _ReportFilter _selectedFilter = _ReportFilter.ready;
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_applySearch);
    _loadReports();
  }

  @override
  void dispose() {
    _searchController.removeListener(_applySearch);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReports({bool showSpinner = true}) async {
    if (_isRefreshing) {
      return;
    }

    if (showSpinner && _allIncidents.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    _isRefreshing = true;

    try {
      final incidents = await ApiService.instance.getSupervisorIncidents();

      if (!mounted) {
        return;
      }

      setState(() {
        _allIncidents = incidents;
        _isLoading = false;
        _isRefreshing = false;
        _errorMessage = null;
      });

      _applySearch();
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _isRefreshing = false;
        _errorMessage =
            error is ApiException ? error.message : 'Could not load reports.';
      });
    }
  }

  bool _matchesFilter(Map<String, dynamic> incident, _ReportFilter filter) {
    final status = (incident['status'] ?? '').toString().toUpperCase();
    final decision =
        (incident['supervisor_decision'] ?? '').toString().toUpperCase();

    switch (filter) {
      case _ReportFilter.ready:
        return status == 'REPORT_SUBMITTED';
      case _ReportFilter.closed:
        return status == 'CLOSED' ||
            status == 'RESOLVED' ||
            status == 'CASE_CLOSED' ||
            decision == 'CLOSE' ||
            decision == 'CLOSED';
      case _ReportFilter.further:
        return status == 'FURTHER_INVESTIGATION' ||
            status == 'REQUEST_FURTHER_INVESTIGATION' ||
            status == 'RETURNED_TO_FORENSICS' ||
            decision == 'REQUEST_FURTHER_INVESTIGATION' ||
            decision == 'FURTHER_INVESTIGATION';
    }
  }

  int _countFor(_ReportFilter filter) {
    return _allIncidents
        .where((incident) => _matchesFilter(incident, filter))
        .length;
  }

  void _applySearch() {
    if (!mounted) {
      return;
    }

    final query = _searchController.text.trim().toLowerCase();

    final base = _allIncidents
        .where((incident) => _matchesFilter(incident, _selectedFilter))
        .toList();

    base.sort((a, b) {
      final aDate = DateTime.tryParse(
        (a['supervisor_reviewed_at'] ??
                a['forwarded_at'] ??
                a['updated_at'] ??
                a['created_at'] ??
                '')
            .toString(),
      );
      final bDate = DateTime.tryParse(
        (b['supervisor_reviewed_at'] ??
                b['forwarded_at'] ??
                b['updated_at'] ??
                b['created_at'] ??
                '')
            .toString(),
      );

      if (aDate == null && bDate == null) {
        return 0;
      }
      if (aDate == null) {
        return 1;
      }
      if (bDate == null) {
        return -1;
      }

      return bDate.compareTo(aDate);
    });

    setState(() {
      if (query.isEmpty) {
        _filteredReports = base;
        return;
      }

      _filteredReports = base.where((incident) {
        final searchable = [
          incident['id'],
          incident['report_type'],
          incident['reason'],
          incident['forensic_classification'],
          incident['forensic_report'],
          incident['supervisor_decision'],
          incident['supervisor_comment'],
        ].whereType<Object>().join(' ').toLowerCase();

        return searchable.contains(query);
      }).toList();
    });
  }

  void _changeFilter(_ReportFilter filter) {
    if (_selectedFilter == filter) {
      return;
    }

    setState(() {
      _selectedFilter = filter;
    });

    _applySearch();
  }

  Future<void> _openReport(Map<String, dynamic> incident) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupervisorFinalReviewScreen(
          incident: incident,
          readOnly: _selectedFilter != _ReportFilter.ready,
        ),
      ),
    );

    await _loadReports(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colors.surface,
        title: const Text(
          'Supervisor Reports',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh reports',
            onPressed:
                _isRefreshing ? null : () => _loadReports(showSpinner: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadReports(showSpinner: false),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _ReportsHeader(
                  filter: _selectedFilter,
                  count: _countFor(_selectedFilter),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _ReportFilterBar(
                  selected: _selectedFilter,
                  readyCount: _countFor(_ReportFilter.ready),
                  closedCount: _countFor(_ReportFilter.closed),
                  furtherCount: _countFor(_ReportFilter.further),
                  onChanged: _changeFilter,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search ${_selectedFilter.title.toLowerCase()}',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: _searchController.clear,
                            icon: const Icon(Icons.close_rounded),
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
                child: _ReadyError(
                  message: _errorMessage!,
                  onRetry: _loadReports,
                ),
              )
            else if (_filteredReports.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _ReportsEmpty(
                  filter: _selectedFilter,
                  hasSearch: _searchController.text.trim().isNotEmpty,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                sliver: SliverList.separated(
                  itemCount: _filteredReports.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final incident = _filteredReports[index];

                    return _ReportCard(
                      incident: incident,
                      filter: _selectedFilter,
                      onTap: () => _openReport(incident),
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

class SupervisorFinalReviewScreen extends StatefulWidget {
  const SupervisorFinalReviewScreen({
    super.key,
    required this.incident,
    this.readOnly = false,
  });

  final Map<String, dynamic> incident;
  final bool readOnly;

  @override
  State<SupervisorFinalReviewScreen> createState() =>
      _SupervisorFinalReviewScreenState();
}

class _SupervisorFinalReviewScreenState
    extends State<SupervisorFinalReviewScreen> {
  late Map<String, dynamic> _incident;

  bool _isSubmitting = false;
  bool _isDownloading = false;
  String? _errorMessage;
  String? _decision;

  bool get _isReadOnly => widget.readOnly;

  String get _incidentId => _incident['id'].toString();

  String get _status => (_incident['status'] ?? '').toString().toUpperCase();

  @override
  void initState() {
    super.initState();
    _incident = Map<String, dynamic>.from(widget.incident);
    _decision = (_incident['supervisor_decision'] ?? '').toString().isEmpty
        ? null
        : _incident['supervisor_decision'].toString();
  }

  String get _classification {
    final value = (_incident['forensic_classification'] ?? '').toString();
    return value.isEmpty ? 'Not classified' : _humanize(value);
  }

  String get _reportText {
    final value = (_incident['forensic_report'] ?? '').toString().trim();
    return value.isEmpty ? 'No forensic report text was returned.' : value;
  }

  String get _notes {
    final value = (_incident['forensic_notes'] ?? '').toString().trim();
    return value.isEmpty ? 'No additional forensic notes.' : value;
  }

  String get _incidentTitle {
    final reason = (_incident['reason'] ?? '').toString();
    final match = RegExp(
      r'Title:\s*(.+)',
      caseSensitive: false,
    ).firstMatch(reason);

    if (match != null) {
      return match.group(1)!.trim();
    }

    return _humanize((_incident['report_type'] ?? 'Incident').toString());
  }

  bool get _hasFinalDecision {
    if (_isReadOnly) {
      return true;
    }

    return {
      'CLOSE',
      'REQUEST_FURTHER_INVESTIGATION',
      'ESCALATE',
    }.contains(_decision);
  }

  String get _conclusionLabel {
    if (_decision != null && _decision!.isNotEmpty) {
      return _decisionLabel(_decision!);
    }

    if (_status == 'CLOSED' || _status == 'RESOLVED') {
      return 'Case closed';
    }

    if (_status == 'FURTHER_INVESTIGATION' ||
        _status == 'RETURNED_TO_FORENSICS') {
      return 'Further investigation requested';
    }

    return _humanize(_status);
  }

  Future<void> _requestDecision(String decision) async {
    if (_isReadOnly || _isSubmitting || _hasFinalDecision) {
      return;
    }

    final commentController = TextEditingController();
    final requiresComment = decision != 'CLOSE';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_decisionTitle(decision)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _decisionDescription(decision),
              style: const TextStyle(height: 1.4),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: commentController,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: requiresComment
                    ? 'Reason / instructions'
                    : 'Closing comment (optional)',
                hintText: 'Record the Supervisor conclusion.',
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final comment = commentController.text.trim();

              if (requiresComment && comment.length < 5) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Enter a reason before continuing.'),
                  ),
                );
                return;
              }

              Navigator.of(context).pop(true);
            },
            child: Text(_decisionAction(decision)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      commentController.dispose();
      return;
    }

    final comment = commentController.text.trim();
    commentController.dispose();

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final updated = await ApiService.instance.submitSupervisorDecision(
        _incidentId,
        decision: decision,
        comment: comment.isEmpty ? null : comment,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _incident = Map<String, dynamic>.from(updated);
        _decision = decision;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'CLOSE'
                ? 'Incident closed successfully.'
                : decision == 'ESCALATE'
                    ? 'Incident escalated to Admin.'
                    : 'Further investigation requested.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not record the final decision.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _buildDownloadContent() {
    final buffer = StringBuffer();

    buffer.writeln('FORENSIC INVESTIGATION REPORT');
    buffer.writeln('=' * 32);
    buffer.writeln();
    buffer.writeln('Incident ID: $_incidentId');
    buffer.writeln('Title: $_incidentTitle');
    buffer.writeln(
      'Report type: ${_humanize((_incident['report_type'] ?? '').toString())}',
    );
    buffer.writeln('Classification: $_classification');
    buffer.writeln('Status: ${_humanize(_status)}');
    buffer.writeln();
    buffer.writeln('FORENSIC REPORT');
    buffer.writeln('-' * 32);
    buffer.writeln(_reportText);
    buffer.writeln();
    buffer.writeln('FORENSIC NOTES');
    buffer.writeln('-' * 32);
    buffer.writeln(_notes);
    buffer.writeln();
    buffer.writeln('SUPERVISOR CONCLUSION');
    buffer.writeln('-' * 32);

    if (_hasFinalDecision) {
      buffer.writeln('Decision: $_conclusionLabel');
      buffer.writeln(
        'Comment: ${(_incident['supervisor_comment'] ?? 'No comment').toString()}',
      );
      buffer.writeln(
        'Reviewed at: ${(_incident['supervisor_reviewed_at'] ?? 'Not recorded').toString()}',
      );
    } else {
      buffer.writeln('No final Supervisor decision has been recorded yet.');
    }

    buffer.writeln();
    buffer.writeln('Generated: ${DateTime.now().toLocal()}');

    return buffer.toString();
  }

  Future<void> _downloadReport() async {
    if (_isDownloading) {
      return;
    }

    setState(() {
      _isDownloading = true;
      _errorMessage = null;
    });

    try {
      final file = File(
        '${Directory.systemTemp.path}/incident_${_incidentId}_report.txt',
      );

      await file.writeAsString(
        _buildDownloadContent(),
        flush: true,
      );

      if (!mounted) {
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Report saved'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The report and Supervisor conclusion were saved as a text file.',
              ),
              const SizedBox(height: 12),
              SelectableText(
                file.path,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final scaffoldMessenger = ScaffoldMessenger.of(context);

                await Clipboard.setData(
                  ClipboardData(text: _buildDownloadContent()),
                );

                if (!context.mounted) {
                  return;
                }

                Navigator.of(context).pop();
                scaffoldMessenger.showSnackBar(
                  const SnackBar(
                    content: Text('Report copied to clipboard.'),
                  ),
                );
              },
              child: const Text('Copy report'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not save the report file.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colors.surface,
        title: Text(
          _isReadOnly ? 'Report Review' : 'Final Review',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Download report',
            onPressed: _isDownloading ? null : _downloadReport,
            icon: _isDownloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          _FinalReviewHeader(
            title: _incidentTitle,
            classification: _classification,
            decided: _hasFinalDecision,
            readOnly: _isReadOnly,
          ),
          const SizedBox(height: 16),
          if (_errorMessage != null) ...[
            _FinalReviewError(message: _errorMessage!),
            const SizedBox(height: 16),
          ],
          _FinalSectionCard(
            title: 'Forensic report',
            icon: Icons.description_outlined,
            child: SelectableText(
              _reportText,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _FinalSectionCard(
            title: 'Forensic notes',
            icon: Icons.notes_rounded,
            child: Text(
              _notes,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _FinalSectionCard(
            title: _isReadOnly ? 'Supervisor outcome' : 'Final conclusion',
            icon: Icons.gavel_rounded,
            child: _hasFinalDecision
                ? _DecisionRecorded(
                    decision: _conclusionLabel,
                    comment: (_incident['supervisor_comment'] ?? '').toString(),
                    readOnly: _isReadOnly,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Review the forensic findings and choose the final outcome.',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _DecisionButton(
                        title: 'Close case',
                        subtitle: 'Accept the findings and close the incident.',
                        icon: Icons.check_circle_outline_rounded,
                        color: const Color(0xFF16A34A),
                        enabled: !_isSubmitting,
                        onTap: () => _requestDecision('CLOSE'),
                      ),
                      const SizedBox(height: 9),
                      _DecisionButton(
                        title: 'Request further investigation',
                        subtitle:
                            'Send the case back to Forensics for more work.',
                        icon: Icons.manage_search_rounded,
                        color: const Color(0xFFEA580C),
                        enabled: !_isSubmitting,
                        onTap: () => _requestDecision(
                          'REQUEST_FURTHER_INVESTIGATION',
                        ),
                      ),
                      const SizedBox(height: 9),
                      _DecisionButton(
                        title: 'Escalate to Admin',
                        subtitle:
                            'Escalate the case for administrative action.',
                        icon: Icons.priority_high_rounded,
                        color: const Color(0xFFDC2626),
                        enabled: !_isSubmitting,
                        onTap: () => _requestDecision('ESCALATE'),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _isDownloading ? null : _downloadReport,
              icon: const Icon(Icons.download_rounded),
              label: Text(
                _hasFinalDecision
                    ? 'Download report and conclusion'
                    : 'Download forensic report',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportsHeader extends StatelessWidget {
  const _ReportsHeader({
    required this.filter,
    required this.count,
  });

  final _ReportFilter filter;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = filter.accent;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent,
            accent.withValues(alpha: 0.84),
            colors.tertiary,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Icon(
              filter.icon,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  filter.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$count ${count == 1 ? 'case' : 'cases'} · ${filter.description}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportFilterBar extends StatelessWidget {
  const _ReportFilterBar({
    required this.selected,
    required this.readyCount,
    required this.closedCount,
    required this.furtherCount,
    required this.onChanged,
  });

  final _ReportFilter selected;
  final int readyCount;
  final int closedCount;
  final int furtherCount;
  final ValueChanged<_ReportFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _FilterTab(
              label: 'Ready',
              count: readyCount,
              selected: selected == _ReportFilter.ready,
              color: _ReportFilter.ready.accent,
              onTap: () => onChanged(_ReportFilter.ready),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _FilterTab(
              label: 'Closed',
              count: closedCount,
              selected: selected == _ReportFilter.closed,
              color: _ReportFilter.closed.accent,
              onTap: () => onChanged(_ReportFilter.closed),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _FilterTab(
              label: 'Further',
              count: furtherCount,
              selected: selected == _ReportFilter.further,
              color: _ReportFilter.further.accent,
              onTap: () => onChanged(_ReportFilter.further),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? color : colors.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? color.withValues(alpha: 0.1)
                      : colors.onSurfaceVariant.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? color : colors.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.incident,
    required this.filter,
    required this.onTap,
  });

  final Map<String, dynamic> incident;
  final _ReportFilter filter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = _titleOf(incident);
    final classification =
        (_incidentField(incident, 'forensic_classification') ??
                'Not classified')
            .toString();
    final accent = filter.accent;
    final dateValue = incident['supervisor_reviewed_at'] ??
        incident['forwarded_at'] ??
        incident['updated_at'];
    final date = DateTime.tryParse((dateValue ?? '').toString())?.toLocal();

    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        filter.icon,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        filter.badge,
                        style: TextStyle(
                          color: accent,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        _humanize(classification),
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (filter != _ReportFilter.ready)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          _conclusionFor(incident),
                          style: TextStyle(
                            color: accent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        date == null ? 'Date unavailable' : _formatDate(date),
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Text(
                      filter == _ReportFilter.ready
                          ? 'Open report'
                          : 'View details',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FinalReviewHeader extends StatelessWidget {
  const _FinalReviewHeader({
    required this.title,
    required this.classification,
    required this.decided,
    required this.readOnly,
  });

  final String title;
  final String classification;
  final bool decided;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: decided
              ? const [Color(0xFF166534), Color(0xFF16A34A)]
              : [colors.primary, colors.tertiary],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.17),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  readOnly
                      ? 'COMPLETED REVIEW'
                      : decided
                          ? 'DECISION RECORDED'
                          : 'AWAITING CONCLUSION',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.verified_outlined,
                color: Colors.white,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.22,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            classification,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FinalSectionCard extends StatelessWidget {
  const _FinalSectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _DecisionRecorded extends StatelessWidget {
  const _DecisionRecorded({
    required this.decision,
    required this.comment,
    required this.readOnly,
  });

  final String decision;
  final String comment;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFF16A34A).withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF16A34A),
                size: 20,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  decision,
                  style: const TextStyle(
                    color: Color(0xFF166534),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            comment.isEmpty ? 'No Supervisor comment was recorded.' : comment,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          if (readOnly) ...[
            const SizedBox(height: 8),
            Text(
              'This case is read-only.',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DecisionButton extends StatelessWidget {
  const _DecisionButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: color.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color, size: 19),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportsEmpty extends StatelessWidget {
  const _ReportsEmpty({
    required this.filter,
    required this.hasSearch,
  });

  final _ReportFilter filter;
  final bool hasSearch;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: filter.accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                filter.icon,
                size: 34,
                color: filter.accent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasSearch
                  ? 'No report matches your search'
                  : 'No ${filter.title.toLowerCase()}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 7),
            Text(
              hasSearch
                  ? 'Try a different search term.'
                  : filter == _ReportFilter.ready
                      ? 'A case appears here after the Forensic Officer submits the final report.'
                      : filter == _ReportFilter.closed
                          ? 'Cases you close will appear here.'
                          : 'Cases you return to Forensics will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadyError extends StatelessWidget {
  const _ReadyError({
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
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, color: colors.error, size: 48),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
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

class _FinalReviewError extends StatelessWidget {
  const _FinalReviewError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: colors.onErrorContainer),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

String _titleOf(Map<String, dynamic> incident) {
  final reason = (incident['reason'] ?? '').toString();
  final match = RegExp(
    r'Title:\s*(.+)',
    caseSensitive: false,
  ).firstMatch(reason);

  if (match != null) {
    return match.group(1)!.trim();
  }

  return _humanize((incident['report_type'] ?? 'Incident').toString());
}

dynamic _incidentField(Map<String, dynamic> incident, String key) {
  return incident[key];
}

String _conclusionFor(Map<String, dynamic> incident) {
  final decision =
      (incident['supervisor_decision'] ?? '').toString().toUpperCase();
  final status = (incident['status'] ?? '').toString().toUpperCase();

  if (decision == 'CLOSE' || status == 'CLOSED' || status == 'RESOLVED') {
    return 'Case closed';
  }

  if (decision == 'REQUEST_FURTHER_INVESTIGATION' ||
      status == 'FURTHER_INVESTIGATION' ||
      status == 'RETURNED_TO_FORENSICS') {
    return 'Further investigation';
  }

  if (decision == 'ESCALATE') {
    return 'Escalated';
  }

  return _humanize(status);
}

String _humanize(String value) {
  if (value.isEmpty) {
    return 'Unknown';
  }

  return value
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .map((word) => word.isEmpty
          ? word
          : '${word.substring(0, 1).toUpperCase()}${word.substring(1)}')
      .join(' ');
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

String _decisionTitle(String decision) {
  switch (decision) {
    case 'CLOSE':
      return 'Close this incident?';
    case 'ESCALATE':
      return 'Escalate to Admin?';
    default:
      return 'Request further investigation?';
  }
}

String _decisionDescription(String decision) {
  switch (decision) {
    case 'CLOSE':
      return 'The case will be closed using the submitted forensic findings.';
    case 'ESCALATE':
      return 'The case will leave the Supervisor queue and be escalated for administrative action.';
    default:
      return 'The Forensic Officer will need to continue the investigation and resubmit the report.';
  }
}

String _decisionAction(String decision) {
  switch (decision) {
    case 'CLOSE':
      return 'Close case';
    case 'ESCALATE':
      return 'Escalate';
    default:
      return 'Request more work';
  }
}

String _decisionLabel(String decision) {
  switch (decision) {
    case 'CLOSE':
      return 'Case closed';
    case 'ESCALATE':
      return 'Escalated to Admin';
    case 'REQUEST_FURTHER_INVESTIGATION':
      return 'Further investigation requested';
    case 'FURTHER_INVESTIGATION':
      return 'Further investigation requested';
    case 'CLOSED':
      return 'Case closed';
    default:
      return _humanize(decision);
  }
}
