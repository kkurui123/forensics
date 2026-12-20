import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class ForensicIncidentDetailsScreen extends StatefulWidget {
  const ForensicIncidentDetailsScreen({
    super.key,
    required this.incident,
  });

  final Map<String, dynamic> incident;

  @override
  State<ForensicIncidentDetailsScreen> createState() =>
      _ForensicIncidentDetailsScreenState();
}

class _ForensicIncidentDetailsScreenState
    extends State<ForensicIncidentDetailsScreen> {
  static const Color _pink = Color(0xFFAD1457);
  static const Color _deepPink = Color(0xFF880E4F);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _mint = Color(0xFFE8F5E9);
  static const Color _blush = Color(0xFFFFF3F8);
  static const Color _ink = Color(0xFF263238);
  static const Color _muted = Color(0xFF607D8B);

  static const Map<String, String> _classifications = {
    'EXAM_SECURITY_BREACH': 'Exam Security Breach',
    'GUARD_MISCONDUCT': 'Guard Misconduct',
    'DATA_BREACH': 'Data Breach',
    'UNAUTHORIZED_ACCESS': 'Unauthorized Access',
    'MESSAGE_TAMPERING': 'Message Tampering',
    'FALSE_REPORT': 'False Report',
    'OTHER': 'Other',
  };

  static const Map<String, String> _examinationTypes = {
    'FILE_ANALYSIS': 'File Analysis',
    'METADATA': 'Metadata',
    'IMAGE_ANALYSIS': 'Image Analysis',
    'LOG_ANALYSIS': 'Log Analysis',
    'HASH_VERIFICATION': 'Hash Verification',
    'VIDEO_ANALYSIS': 'Video Analysis',
    'AUDIO_ANALYSIS': 'Audio Analysis',
    'OTHER': 'Other',
  };

  final TextEditingController _summaryController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _conclusionController = TextEditingController();
  final TextEditingController _recommendationsController =
      TextEditingController();
  final TextEditingController _reportController = TextEditingController();

  Map<String, dynamic> _incident = {};
  Map<String, dynamic> _investigation = {};
  List<Map<String, dynamic>> _evidence = [];
  List<Map<String, dynamic>> _examinations = [];
  List<Map<String, dynamic>> _timeline = [];

  String _classification = 'OTHER';
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hydrated = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _incident = Map<String, dynamic>.from(widget.incident);
    _loadDetail();
  }

  @override
  void dispose() {
    _summaryController.dispose();
    _notesController.dispose();
    _conclusionController.dispose();
    _recommendationsController.dispose();
    _reportController.dispose();
    super.dispose();
  }

  String get _incidentId =>
      (_incident['id'] ?? widget.incident['id']).toString();

  String get _status => (_incident['status'] ?? '').toString();

  bool get _canEdit => !{
        'REPORT_SUBMITTED',
        'CLOSED',
        'ESCALATED',
        'REJECTED',
      }.contains(_status);

  Future<void> _loadDetail({bool hydrate = true}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await ApiService.instance.getForensicIncidentDetail(
        _incidentId,
      );

      if (!mounted) {
        return;
      }

      final incident = data['incident'];
      final investigation = data['investigation'];

      setState(() {
        if (incident is Map) {
          _incident = Map<String, dynamic>.from(incident);
        }

        if (investigation is Map) {
          _investigation = Map<String, dynamic>.from(investigation);
        }

        _evidence = _mapList(data['evidence']);
        _examinations = _mapList(data['examinations']);
        _timeline = _mapList(data['timeline']);
      });

      if (hydrate && !_hydrated) {
        _hydrateForm();
        _hydrated = true;
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not load the investigation.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) {
      return [];
    }

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  void _hydrateForm() {
    final classification = (_investigation['classification'] ??
            _incident['forensic_classification'] ??
            '')
        .toString();

    _classification =
        _classifications.containsKey(classification) ? classification : 'OTHER';

    _summaryController.text = (_investigation['summary'] ?? '').toString();
    _notesController.text = (_investigation['notes'] ?? '').toString();
    _conclusionController.text =
        (_investigation['conclusion'] ?? '').toString();
    _recommendationsController.text =
        (_investigation['recommendations'] ?? '').toString();
    _reportController.text = (_investigation['report_text'] ?? '').toString();
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) {
      return null;
    }

    return DateTime.tryParse(value.toString())?.toLocal();
  }

  String _formatDate(DateTime? value) {
    if (value == null) {
      return 'Not recorded';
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

    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final period = value.hour >= 12 ? 'PM' : 'AM';

    return '${value.day} ${months[value.month - 1]} ${value.year}, '
        '$hour:$minute $period';
  }

  Future<void> _saveDraft() async {
    if (_isSaving) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ApiService.instance.saveForensicDraft(
        _incidentId,
        classification: _classification,
        summary: _textOrNull(_summaryController.text),
        notes: _textOrNull(_notesController.text),
        conclusion: _textOrNull(_conclusionController.text),
        recommendations: _textOrNull(_recommendationsController.text),
        reportText: _textOrNull(_reportController.text),
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Draft saved. The report has not been submitted.'),
        ),
      );

      await _loadDetail(hydrate: false);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage =
            error is ApiException ? error.message : 'Could not save the draft.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _submitReport() async {
    if (_isSaving) {
      return;
    }

    final summary = _summaryController.text.trim();
    final conclusion = _conclusionController.text.trim();
    final reportText = _reportController.text.trim();

    if (_examinations.isEmpty) {
      setState(() {
        _errorMessage =
            'Record at least one evidence examination before submitting.';
      });
      return;
    }

    if (summary.length < 10) {
      setState(() {
        _errorMessage = 'The summary must be at least 10 characters.';
      });
      return;
    }

    if (conclusion.length < 10) {
      setState(() {
        _errorMessage = 'The conclusion must be at least 10 characters.';
      });
      return;
    }

    if (reportText.length < 20) {
      setState(() {
        _errorMessage = 'The final report must be at least 20 characters.';
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit final report?'),
        content: const Text(
          'The Supervisor will receive this report for final review. '
          'You cannot edit it until further investigation is requested.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ApiService.instance.submitForensicReport(
        _incidentId,
        classification: _classification,
        summary: summary,
        conclusion: conclusion,
        reportText: reportText,
        notes: _textOrNull(_notesController.text),
        recommendations: _textOrNull(_recommendationsController.text),
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Final report submitted to the Supervisor.'),
        ),
      );

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not submit the report.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  String? _textOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _openExaminationDialog(
    Map<String, dynamic> evidence,
  ) async {
    if (!_canEdit) {
      return;
    }

    final toolController = TextEditingController();
    final findingsController = TextEditingController();
    final hashController = TextEditingController();

    String selectedType = 'FILE_ANALYSIS';

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Examine evidence'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      (evidence['file_name'] ?? 'Evidence').toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _green,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      items: _examinationTypes.entries
                          .map(
                            (entry) => DropdownMenuItem<String>(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedType = value;
                          });
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Examination type',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: toolController,
                      decoration: const InputDecoration(
                        labelText: 'Tool used',
                        hintText: 'Example: ExifTool, Wireshark',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: findingsController,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Findings',
                        hintText: 'Record what the examination revealed.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: hashController,
                      decoration: const InputDecoration(
                        labelText: 'Result hash (optional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final findings = findingsController.text.trim();

                    if (findings.length < 5) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Findings must be at least 5 characters.',
                          ),
                        ),
                      );
                      return;
                    }

                    Navigator.of(context).pop({
                      'examination_type': selectedType,
                      'tool_used': toolController.text.trim(),
                      'findings': findings,
                      'result_hash': hashController.text.trim(),
                    });
                  },
                  child: const Text('Save examination'),
                ),
              ],
            );
          },
        );
      },
    );

    toolController.dispose();
    findingsController.dispose();
    hashController.dispose();

    if (result == null || !mounted) {
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    try {
      await ApiService.instance.addEvidenceExamination(
        evidence['id'].toString(),
        examinationType: result['examination_type'] as String,
        findings: result['findings'] as String,
        toolUsed: _textOrNull(result['tool_used'] as String),
        resultHash: _textOrNull(result['result_hash'] as String),
        startedAt: DateTime.now(),
        completedAt: DateTime.now(),
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Examination recorded.')),
      );

      await _loadDetail(hydrate: false);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not record the examination.';
      });
    }
  }

  Future<void> _openTimelineDialog() async {
    if (!_canEdit) {
      return;
    }

    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final referenceController = TextEditingController();

    String sourceType = 'EVIDENCE';

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add timeline event'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Event title',
                        hintText: 'Example: Guard uploaded gate photo',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: sourceType,
                      items: const [
                        DropdownMenuItem(
                          value: 'EVIDENCE',
                          child: Text('Evidence'),
                        ),
                        DropdownMenuItem(
                          value: 'WITNESS',
                          child: Text('Witness'),
                        ),
                        DropdownMenuItem(
                          value: 'CCTV',
                          child: Text('CCTV'),
                        ),
                        DropdownMenuItem(
                          value: 'LOG',
                          child: Text('Log'),
                        ),
                        DropdownMenuItem(
                          value: 'SYSTEM',
                          child: Text('System'),
                        ),
                        DropdownMenuItem(
                          value: 'GUARD_REPORT',
                          child: Text('Guard report'),
                        ),
                        DropdownMenuItem(
                          value: 'OTHER',
                          child: Text('Other'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            sourceType = value;
                          });
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Source',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: referenceController,
                      decoration: const InputDecoration(
                        labelText: 'Source reference (optional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = titleController.text.trim();

                    if (title.length < 2) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Enter an event title.'),
                        ),
                      );
                      return;
                    }

                    Navigator.of(context).pop({
                      'title': title,
                      'description': descriptionController.text.trim(),
                      'source_type': sourceType,
                      'source_reference': referenceController.text.trim(),
                    });
                  },
                  child: const Text('Add event'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    descriptionController.dispose();
    referenceController.dispose();

    if (result == null || !mounted) {
      return;
    }

    try {
      await ApiService.instance.addIncidentTimeline(
        _incidentId,
        eventTime: DateTime.now(),
        title: result['title'] as String,
        description: _textOrNull(result['description'] as String),
        sourceType: result['source_type'] as String,
        sourceReference: _textOrNull(result['source_reference'] as String),
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Timeline event added.')),
      );

      await _loadDetail(hydrate: false);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not add the timeline event.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _blush,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _pink,
        foregroundColor: Colors.white,
        title: const Text(
          'Forensic Investigation',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: _isLoading && _investigation.isEmpty
            ? const Center(child: CircularProgressIndicator(color: _pink))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 16),
                      if (_errorMessage != null) ...[
                        _buildError(),
                        const SizedBox(height: 16),
                      ],
                      _buildOverview(),
                      const SizedBox(height: 16),
                      _buildEvidenceSection(),
                      const SizedBox(height: 16),
                      _buildExaminationsSection(),
                      const SizedBox(height: 16),
                      _buildTimelineSection(),
                      const SizedBox(height: 16),
                      _buildReportSection(),
                      const SizedBox(height: 20),
                      _buildActions(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_deepPink, _pink, _green],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _pink.withValues(alpha: 0.24),
            blurRadius: 24,
            offset: const Offset(0, 12),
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
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.biotech_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  (_incident['report_type'] ?? 'Incident')
                      .toString()
                      .replaceAll('_', ' '),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _statusPill(),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            (_incident['reason'] ?? _incident['description'] ?? '').toString(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.5,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: Text(
        _status.replaceAll('_', ' '),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEF9A9A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFC62828)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: Color(0xFFB71C1C),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    final createdAt = _parseDate(_incident['created_at']);
    final forwardedAt = _parseDate(_incident['forwarded_at']);
    final occurredAt = _parseDate(
      _incident['incident_time'] ??
          _incident['occurred_at'] ??
          _incident['event_time'],
    );

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            icon: Icons.schedule_rounded,
            title: 'Incident dates',
            color: _green,
          ),
          const SizedBox(height: 16),
          _dateRow(
            icon: Icons.send_rounded,
            label: 'Reported at',
            value: _formatDate(createdAt),
            color: _pink,
          ),
          const SizedBox(height: 12),
          _dateRow(
            icon: Icons.warning_amber_rounded,
            label: 'Incident happened',
            value: _formatDate(occurredAt),
            color: _green,
          ),
          const SizedBox(height: 12),
          _dateRow(
            icon: Icons.forward_to_inbox_rounded,
            label: 'Forwarded to forensics',
            value: _formatDate(forwardedAt),
            color: _pink,
          ),
        ],
      ),
    );
  }

  Widget _dateRow({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: _muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEvidenceSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            icon: Icons.inventory_2_rounded,
            title: 'Evidence (${_evidence.length})',
            color: _pink,
          ),
          const SizedBox(height: 8),
          if (_evidence.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No evidence has been attached to this case.',
                style: TextStyle(color: _muted),
              ),
            )
          else
            ..._evidence.map(_buildEvidenceItem),
        ],
      ),
    );
  }

  Widget _buildEvidenceItem(Map<String, dynamic> evidence) {
    final fileName = (evidence['file_name'] ?? 'Evidence').toString();
    final evidenceType = (evidence['evidence_type'] ?? 'OTHER').toString();

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _mint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _green.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.insert_drive_file_rounded,
              color: _green,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$evidenceType • ${evidence['custody_status'] ?? 'SUBMITTED'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _muted,
                  ),
                ),
                if ((evidence['description'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    evidence['description'].toString(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: _muted,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_canEdit)
            TextButton(
              onPressed: () => _openExaminationDialog(evidence),
              child: const Text('Examine'),
            ),
        ],
      ),
    );
  }

  Widget _buildExaminationsSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            icon: Icons.science_rounded,
            title: 'Evidence examinations (${_examinations.length})',
            color: _green,
          ),
          const SizedBox(height: 8),
          if (_examinations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No examination results have been recorded yet.',
                style: TextStyle(color: _muted),
              ),
            )
          else
            ..._examinations.map(
              (item) => Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _blush,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _examinationTypes[item['examination_type']?.toString()] ??
                          item['examination_type'].toString(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _pink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item['findings']?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: _ink,
                      ),
                    ),
                    if ((item['tool_used'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Tool: ${item['tool_used']}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: _muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _sectionTitle(
                  icon: Icons.timeline_rounded,
                  title: 'Incident timeline (${_timeline.length})',
                  color: _pink,
                ),
              ),
              if (_canEdit)
                TextButton.icon(
                  onPressed: _openTimelineDialog,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add event'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_timeline.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No timeline events have been recorded.',
                style: TextStyle(color: _muted),
              ),
            )
          else
            ..._timeline.map(
              (event) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: _green,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 2,
                          height: 42,
                          color: _green.withValues(alpha: 0.2),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event['title']?.toString() ?? 'Event',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _formatDate(_parseDate(event['event_time'])),
                            style: const TextStyle(
                              fontSize: 11,
                              color: _pink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if ((event['description'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              event['description'].toString(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: _muted,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReportSection() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            icon: Icons.description_rounded,
            title: 'Investigation report',
            color: _green,
          ),
          if (!_canEdit) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _mint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_rounded, color: _green, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This report has been submitted and is awaiting '
                      'Supervisor review.',
                      style: TextStyle(
                        color: _green,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _classification,
            items: _classifications.entries
                .map(
                  (entry) => DropdownMenuItem<String>(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: !_canEdit
                ? null
                : (value) {
                    if (value != null) {
                      setState(() {
                        _classification = value;
                      });
                    }
                  },
            decoration: const InputDecoration(
              labelText: 'Classification',
              prefixIcon: Icon(Icons.category_rounded, color: _pink),
            ),
          ),
          const SizedBox(height: 16),
          _field(
            controller: _summaryController,
            label: 'Summary',
            hint: 'Summarise what the investigation covered.',
            lines: 3,
          ),
          const SizedBox(height: 14),
          _field(
            controller: _notesController,
            label: 'Findings and notes',
            hint: 'Describe evidence, findings, and observations.',
            lines: 5,
          ),
          const SizedBox(height: 14),
          _field(
            controller: _conclusionController,
            label: 'Conclusion',
            hint: 'State the final forensic finding.',
            lines: 3,
          ),
          const SizedBox(height: 14),
          _field(
            controller: _recommendationsController,
            label: 'Recommendations',
            hint: 'Recommend corrective or disciplinary action.',
            lines: 3,
          ),
          const SizedBox(height: 14),
          _field(
            controller: _reportController,
            label: 'Full report',
            hint: 'Write the complete forensic report.',
            lines: 7,
          ),
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required int lines,
  }) {
    return TextField(
      controller: controller,
      enabled: _canEdit && !_isSaving,
      maxLines: lines,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
      ),
    );
  }

  Widget _buildActions() {
    if (!_canEdit) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _isSaving ? null : _saveDraft,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save Draft'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _green,
              side: const BorderSide(color: _green),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: _isSaving ? null : _submitReport,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: const Text('Submit Report'),
            style: FilledButton.styleFrom(
              backgroundColor: _pink,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _pink.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: _deepPink.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle({
    required IconData icon,
    required String title,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ),
      ],
    );
  }
}
