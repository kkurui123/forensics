import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'forensic_incident_details_screen.dart';

class ForensicIncidentsScreen extends StatefulWidget {
  const ForensicIncidentsScreen({super.key});

  @override
  State<ForensicIncidentsScreen> createState() =>
      _ForensicIncidentsScreenState();
}

class _ForensicIncidentsScreenState extends State<ForensicIncidentsScreen> {
  List<Map<String, dynamic>> _incidents = [];

  bool _isLoading = true;
  String? _errorMessage;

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

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'FORWARDED':
        return const Color(0xFFEF6C00);
      case 'UNDER_INVESTIGATION':
        return const Color(0xFF1E88E5);
      case 'FURTHER_INVESTIGATION':
        return const Color(0xFF8E24AA);
      case 'REPORT_SUBMITTED':
        return const Color(0xFF00897B);
      case 'CLOSED':
        return const Color(0xFF2E7D32);
      case 'ESCALATED':
        return const Color(0xFFC62828);
      default:
        return const Color(0xFF78909C);
    }
  }

  String _statusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'FORWARDED':
        return 'Assigned';
      case 'UNDER_INVESTIGATION':
        return 'Investigating';
      case 'FURTHER_INVESTIGATION':
        return 'Further investigation';
      case 'REPORT_SUBMITTED':
        return 'Report submitted';
      case 'CLOSED':
        return 'Closed';
      case 'ESCALATED':
        return 'Escalated';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  String _reportLabel(String value) {
    return value
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assigned Incidents'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadIncidents,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : _incidents.isEmpty
                    ? const Center(
                        child: Text(
                          'No incidents have been assigned to you yet.',
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _incidents.length,
                        itemBuilder: (context, index) {
                          final incident = _incidents[index];
                          final status = (incident['status'] ?? '').toString();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              title: Text(
                                _reportLabel(
                                  (incident['report_type'] ?? 'Incident')
                                      .toString(),
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _statusColor(status)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _statusLabel(status),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _statusColor(status),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    incident['reason'] ?? '',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                              isThreeLine: true,
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                              ),
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        ForensicIncidentDetailsScreen(
                                      incident: incident,
                                    ),
                                  ),
                                );

                                await _loadIncidents();
                              },
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
