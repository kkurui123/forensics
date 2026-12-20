import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../services/api_service.dart';
import '../services/notification_store.dart';
import 'my_profile_screen.dart';
import 'notification_controls_screen.dart';

class GuardIncidentScreen extends StatefulWidget {
  const GuardIncidentScreen({
    super.key,
    required this.user,
  });

  final Map<String, dynamic> user;

  @override
  State<GuardIncidentScreen> createState() => _GuardIncidentScreenState();
}

class _GuardIncidentScreenState extends State<GuardIncidentScreen> {
  Map<String, dynamic> _currentUser = {};
  int _notificationCount = 0;

  String get fullName =>
      (_currentUser['full_name'] ?? _currentUser['name'] ?? 'Guard').toString();

  String get zone => (_currentUser['zone'] ?? '').toString();

  String get profilePhotoUrl =>
      (_currentUser['profile_photo_url'] ?? '').toString();

  String get _initial {
    final name = fullName.trim();
    return name.isEmpty ? 'G' : name[0].toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _currentUser = Map<String, dynamic>.from(widget.user);
    _loadNotificationCount();
  }

  Future<void> _loadNotificationCount() async {
    final notifications = await NotificationStore.getNotifications();

    if (!mounted) {
      return;
    }

    setState(() {
      _notificationCount = notifications.length;
    });
  }

  Future<void> _refreshCurrentUser() async {
    try {
      final user = await ApiService.instance.getCurrentUser();

      if (!mounted) {
        return;
      }

      setState(() {
        _currentUser = user;
      });
    } catch (_) {
      // Keep existing user information if refresh fails.
    }
  }

  Future<void> _openMyProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyProfileScreen(
          fullName: fullName,
          email: (_currentUser['email'] ?? '').toString(),
          phone: (_currentUser['phone'] ?? '').toString(),
          zone: zone,
          profilePhotoUrl: profilePhotoUrl,
        ),
      ),
    );

    await _refreshCurrentUser();

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const NotificationControlsScreen(),
      ),
    );

    await _loadNotificationCount();
  }

  Future<void> _openReportIncidentSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ReportIncidentSheet(),
    );
  }

  Widget _buildProfileAvatar() {
    if (profilePhotoUrl.isEmpty) {
      return CircleAvatar(
        radius: 24,
        backgroundColor: const Color(0xFF3C759D),
        child: Text(
          _initial,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }

    final fullUrl = profilePhotoUrl.startsWith('http')
        ? profilePhotoUrl
        : '${ApiService.baseUrl}$profilePhotoUrl';

    return CircleAvatar(
      radius: 24,
      backgroundColor: const Color(0xFF3C759D),
      backgroundImage: NetworkImage(fullUrl),
      onBackgroundImageError: (error, stackTrace) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF17212B),
      drawer: Drawer(
        backgroundColor: const Color(0xFF17212B),
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFF22303F),
                ),
                child: Row(
                  children: [
                    _buildProfileAvatar(),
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
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            zone,
                            style: const TextStyle(
                              color: Color(0xFFAFC2D3),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(
                  Icons.directions_rounded,
                  color: Color(0xFF80C7FF),
                ),
                title: const Text(
                  'Report Incident',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Send incident and evidence to Supervisor',
                  style: TextStyle(
                    color: Color(0xFFAFC2D3),
                    fontSize: 12,
                  ),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _openReportIncidentSheet();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.notifications_none_rounded,
                  color: Color(0xFF80C7FF),
                ),
                title: const Text(
                  'Notifications',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _openNotifications();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.person_outline,
                  color: Color(0xFF80C7FF),
                ),
                title: const Text(
                  'My Profile',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _openMyProfile();
                },
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 96,
        title: Row(
          children: [
            _buildProfileAvatar(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Incidents',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFFB4CADD),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    zone,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFB4CADD),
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
                Color(0xFF24384B),
                Color(0xFF203247),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: _notificationCount > 0,
              label: Text(
                _notificationCount > 99 ? '99+' : _notificationCount.toString(),
              ),
              child: const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroCard(),
                const SizedBox(height: 18),
                _buildEvidenceStrip(),
                const SizedBox(height: 18),
                _buildProcessCard(),
                const SizedBox(height: 18),
                _buildInfoCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF295B84),
            Color(0xFF1F415E),
            Color(0xFF1A3247),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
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
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF80C7FF).withValues(alpha: 0.5),
                  ),
                ),
                child: const Icon(
                  Icons.report_problem_rounded,
                  size: 32,
                  color: Color(0xFFA9DBFF),
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Report an incident',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Send facts and evidence directly to your Supervisor.',
                      style: TextStyle(
                        color: Color(0xFFBBD5E8),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _openReportIncidentSheet,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF64B5F6),
                foregroundColor: const Color(0xFF0D2B40),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.add_alert_rounded),
              label: const Text(
                'Start Incident Report',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEvidenceStrip() {
    const items = [
      (Icons.photo_camera_outlined, 'Photos'),
      (Icons.videocam_outlined, 'Videos'),
      (Icons.mic_none_rounded, 'Voice'),
      (Icons.attach_file_rounded, 'Files'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2C3A),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF2C4054)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Evidence you can attach',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: items.map((item) {
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: const BoxDecoration(
                        color: Color(0xFF294A66),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.$1,
                        color: const Color(0xFFA9DBFF),
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.$2,
                      style: const TextStyle(
                        color: Color(0xFFAFC2D3),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessCard() {
    const steps = [
      (
        '1',
        'Describe what happened',
        'Add the incident type, time, and location.'
      ),
      (
        '2',
        'Attach evidence',
        'Attach photos, videos, files, or a voice note.'
      ),
      (
        '3',
        'Supervisor reviews',
        'Your Supervisor receives the report and evidence.'
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF243447),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF334B61)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How reporting works',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          ...steps.map((step) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFF315573),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      step.$1,
                      style: const TextStyle(
                        color: Color(0xFFA9DBFF),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.$2,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          step.$3,
                          style: const TextStyle(
                            color: Color(0xFFAFC2D3),
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2A38),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF2A4154)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.shield_outlined,
            color: Color(0xFF80C7FF),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Submit accurate information. False reports and misleading '
              'evidence can be investigated under the disciplinary process.',
              style: TextStyle(
                color: Color(0xFFAFC2D3),
                fontSize: 12,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuardAttachment {
  const _GuardAttachment({
    required this.name,
    required this.path,
    required this.evidenceType,
    required this.mimeType,
    this.bytes,
    this.duration,
  });

  final String name;
  final String path;
  final String evidenceType;
  final String mimeType;
  final Uint8List? bytes;
  final Duration? duration;

  bool get isPhoto => evidenceType == 'PHOTO';
  bool get isVoice => evidenceType == 'AUDIO';
}

class ReportIncidentSheet extends StatefulWidget {
  const ReportIncidentSheet({super.key});

  @override
  State<ReportIncidentSheet> createState() => _ReportIncidentSheetState();
}

class _ReportIncidentSheetState extends State<ReportIncidentSheet> {
  static const Color _surface = Color(0xFF243447);
  static const Color _surfaceAlt = Color(0xFF1E2C3A);
  static const Color _accent = Color(0xFF64B5F6);
  static const Color _muted = Color(0xFFAFC2D3);
  static const int _maxAttachmentBytes = 20 * 1024 * 1024;

  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _detailsController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final List<_GuardAttachment> _attachments = [];
  final AudioRecorder _recorder = AudioRecorder();

  Timer? _recordingTimer;
  Duration _recordingDuration = Duration.zero;
  DateTime _happenedAt = DateTime.now();
  bool _isRecording = false;
  bool _isSubmitting = false;
  String? _uploadStatus;
  String? _selectedIncidentType;

  static const List<String> _incidentTypes = [
    'Student safety concern',
    'Medical emergency',
    'Fire, smoke, or gas smell',
    'Fight or physical assault',
    'Threat or intimidation',
    'Sexual harassment or assault concern',
    'Theft or stolen property',
    'Burglary or break-in',
    'Vandalism or property damage',
    'Unauthorized person on campus',
    'Suspicious person or activity',
    'Lost student ID or access card',
    'Gate or access-control problem',
    'Crowd control issue',
    'Traffic or parking incident',
    'Alcohol or drug concern',
    'Weapon reported or seen',
    'Power failure or unsafe building condition',
    'Guard needs direction',
    'Guard needs zone change',
    'Other incident',
  ];

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _recorder.dispose();
    _locationController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime value) {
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

  String _formatDuration(Duration value) {
    final minutes = value.inMinutes.toString().padLeft(2, '0');
    final seconds = (value.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _pickHappenedAt() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _happenedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'When did the incident happen?',
    );

    if (date == null || !mounted) {
      return;
    }

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_happenedAt),
      helpText: 'Select incident time',
    );

    if (time == null || !mounted) {
      return;
    }

    setState(() {
      _happenedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  String _mimeFor(String name) {
    final lower = name.toLowerCase();

    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return 'image/jpeg';
    }
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    if (lower.endsWith('.mp4')) {
      return 'video/mp4';
    }
    if (lower.endsWith('.mov')) {
      return 'video/quicktime';
    }
    if (lower.endsWith('.mkv')) {
      return 'video/x-matroska';
    }
    if (lower.endsWith('.m4a')) {
      return 'audio/mp4';
    }
    if (lower.endsWith('.mp3')) {
      return 'audio/mpeg';
    }
    if (lower.endsWith('.wav')) {
      return 'audio/wav';
    }
    if (lower.endsWith('.pdf')) {
      return 'application/pdf';
    }

    return 'application/octet-stream';
  }

  Future<void> _pickAttachment({
    required FileType type,
    required String evidenceType,
  }) async {
    if (_isSubmitting || _isRecording) {
      return;
    }

    try {
      final file = await FilePicker.pickFile(type: type);

      if (file == null || !mounted) {
        return;
      }

      final bytes = await file.readAsBytes();

      if (!mounted) {
        return;
      }

      if (bytes.isEmpty) {
        _showMessage('The selected file is empty.');
        return;
      }

      if (bytes.length > _maxAttachmentBytes) {
        _showMessage('Choose a file smaller than 20 MB.');
        return;
      }

      final dynamic dynamicFile = file;
      final path = dynamicFile.path?.toString() ?? '';

      if (path.isEmpty) {
        _showMessage('This file cannot be uploaded from this device.');
        return;
      }

      setState(() {
        _attachments.add(
          _GuardAttachment(
            name: file.name,
            path: path,
            evidenceType: evidenceType,
            mimeType: _mimeFor(file.name),
            bytes: evidenceType == 'PHOTO' ? bytes : null,
          ),
        );
      });
    } catch (_) {
      _showMessage('Unable to select the file. Please try again.');
    }
  }

  Future<void> _toggleRecording() async {
    if (_isSubmitting) {
      return;
    }

    if (_isRecording) {
      try {
        final path = await _recorder.stop();
        final duration = _recordingDuration;

        _recordingTimer?.cancel();

        if (!mounted) {
          return;
        }

        setState(() {
          _isRecording = false;
          _recordingDuration = Duration.zero;
        });

        if (path == null || path.isEmpty) {
          _showMessage('The voice recording could not be saved.');
          return;
        }

        setState(() {
          _attachments.add(
            _GuardAttachment(
              name: 'Voice note ${_attachments.length + 1}.m4a',
              path: path,
              evidenceType: 'AUDIO',
              mimeType: 'audio/mp4',
              duration: duration,
            ),
          );
        });
      } catch (_) {
        _showMessage('Could not stop the recording.');
      }

      return;
    }

    try {
      final hasPermission = await _recorder.hasPermission();

      if (!hasPermission) {
        _showMessage('Microphone permission is required for voice notes.');
        return;
      }

      final directory = await getTemporaryDirectory();
      final path =
          '${directory.path}/guard_incident_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isRecording = true;
        _recordingDuration = Duration.zero;
      });

      _recordingTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) {
          if (mounted) {
            setState(() {
              _recordingDuration += const Duration(seconds: 1);
            });
          }
        },
      );
    } catch (_) {
      _showMessage('Could not start the recording.');
    }
  }

  void _removeAttachment(int index) {
    if (_isSubmitting) {
      return;
    }

    setState(() {
      _attachments.removeAt(index);
    });
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _submitRequest() async {
    if (_isSubmitting || _isRecording) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedIncidentType == null) {
      _showMessage('Choose the type of incident.');
      return;
    }

    final location = _locationController.text.trim();
    final details = _detailsController.text.trim();

    final reason = '''
Incident type: $_selectedIncidentType
Location / Zone: $location
Incident happened: ${_formatDateTime(_happenedAt)}
Attachments: ${_attachments.length}

Details:
$details
''';

    setState(() {
      _isSubmitting = true;
      _uploadStatus = 'Creating incident report…';
    });

    try {
      final incident = await ApiService.instance.createIncident(
        reportType: 'SECURITY_INCIDENT',
        reason: reason,
      );

      final incidentId = incident['id']?.toString() ?? '';

      if (incidentId.isEmpty) {
        throw const ApiException(
          'The server did not return the created incident.',
        );
      }

      for (var index = 0; index < _attachments.length; index++) {
        final attachment = _attachments[index];

        if (!mounted) {
          return;
        }

        setState(() {
          _uploadStatus =
              'Uploading evidence ${index + 1} of ${_attachments.length}…';
        });

        final uploaded = await ApiService.instance.uploadMessageAttachment(
          filePath: attachment.path,
          contentType: attachment.mimeType,
        );

        final fileUrl = (uploaded['file_url'] ??
                uploaded['url'] ??
                uploaded['secure_url'] ??
                uploaded['attachment_url'])
            ?.toString();

        if (fileUrl == null || fileUrl.isEmpty) {
          throw const ApiException(
            'An attachment was uploaded without a file URL.',
          );
        }

        await ApiService.instance.submitIncidentEvidence(
          incidentId: incidentId,
          evidenceType: attachment.evidenceType,
          fileName: attachment.name,
          fileUrl: fileUrl,
          description: attachment.isVoice
              ? 'Voice note recorded by Guard'
              : 'Incident evidence uploaded by Guard',
        );
      }

      if (!mounted) {
        return;
      }

      final count = _attachments.length;

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'Incident sent to your Supervisor for direction.'
                : 'Incident and $count evidence item(s) sent to your '
                    'Supervisor.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not send the incident. Please try again.';

      _showMessage(message);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _uploadStatus = null;
        });
      }
    }
  }

  Widget _buildIncidentType() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF334B61)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedIncidentType,
          isExpanded: true,
          dropdownColor: _surface,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: _muted,
          ),
          hint: const Text(
            'Choose incident type',
            style: TextStyle(color: _muted, fontSize: 15),
          ),
          items: _incidentTypes.map((type) {
            return DropdownMenuItem<String>(
              value: type,
              child: Text(
                type,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                ),
              ),
            );
          }).toList(),
          onChanged: _isSubmitting
              ? null
              : (value) {
                  setState(() {
                    _selectedIncidentType = value;
                  });
                },
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required int maxLines,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_isSubmitting,
      maxLines: maxLines,
      cursorColor: _accent,
      textCapitalization: TextCapitalization.sentences,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        height: 1.5,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        labelStyle: const TextStyle(color: _muted),
        floatingLabelStyle: const TextStyle(color: _accent),
        hintStyle: const TextStyle(color: _muted, fontSize: 15),
        filled: true,
        fillColor: _surface,
        contentPadding: const EdgeInsets.all(20),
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
          borderSide: const BorderSide(color: _accent, width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFFF7B94)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFFFF7B94),
            width: 1.3,
          ),
        ),
        errorStyle: const TextStyle(
          color: Color(0xFFFF9AAF),
          fontSize: 12,
        ),
      ),
      validator: validator,
    );
  }

  Widget _attachmentButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool active = false,
  }) {
    return Expanded(
      child: Material(
        color: active ? const Color(0xFF4A1C2A) : _surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Column(
              children: [
                Icon(
                  icon,
                  color: active ? const Color(0xFFFF8AA3) : _accent,
                  size: 22,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: active ? const Color(0xFFFF8AA3) : _muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _attachmentPreview(_GuardAttachment attachment) {
    if (attachment.isPhoto && attachment.bytes != null) {
      return Image.memory(
        attachment.bytes!,
        fit: BoxFit.cover,
      );
    }

    final IconData icon;

    if (attachment.evidenceType == 'VIDEO') {
      icon = Icons.play_circle_outline;
    } else if (attachment.evidenceType == 'AUDIO') {
      icon = Icons.mic_none_rounded;
    } else {
      icon = Icons.insert_drive_file_outlined;
    }

    return Container(
      color: const Color(0xFF315573),
      child: Icon(
        icon,
        color: const Color(0xFFA9DBFF),
      ),
    );
  }

  Widget _buildAttachments() {
    final disabled = _isSubmitting || _isRecording;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Evidence attachments',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Attach photos, videos, files, or record a voice note.',
          style: TextStyle(color: _muted, fontSize: 12, height: 1.45),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _attachmentButton(
              icon: Icons.photo_camera_outlined,
              label: 'Photo',
              onTap: disabled
                  ? null
                  : () => _pickAttachment(
                        type: FileType.image,
                        evidenceType: 'PHOTO',
                      ),
            ),
            const SizedBox(width: 8),
            _attachmentButton(
              icon: Icons.videocam_outlined,
              label: 'Video',
              onTap: disabled
                  ? null
                  : () => _pickAttachment(
                        type: FileType.video,
                        evidenceType: 'VIDEO',
                      ),
            ),
            const SizedBox(width: 8),
            _attachmentButton(
              icon: Icons.attach_file_rounded,
              label: 'File',
              onTap: disabled
                  ? null
                  : () => _pickAttachment(
                        type: FileType.any,
                        evidenceType: 'DOCUMENT',
                      ),
            ),
            const SizedBox(width: 8),
            _attachmentButton(
              icon: _isRecording
                  ? Icons.stop_circle_outlined
                  : Icons.mic_none_rounded,
              label:
                  _isRecording ? _formatDuration(_recordingDuration) : 'Voice',
              onTap: _isSubmitting ? null : _toggleRecording,
              active: _isRecording,
            ),
          ],
        ),
        if (_isRecording) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF4A1C2A),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.graphic_eq_rounded,
                  color: Color(0xFFFF8AA3),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Recording… ${_formatDuration(_recordingDuration)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _toggleRecording,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF8AA3),
                  ),
                  child: const Text('Stop'),
                ),
              ],
            ),
          ),
        ],
        if (_attachments.isNotEmpty) ...[
          const SizedBox(height: 14),
          ...List.generate(_attachments.length, (index) {
            final attachment = _attachments[index];

            return Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF334B61)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: _attachmentPreview(attachment),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          attachment.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          attachment.duration != null
                              ? '${attachment.evidenceType} • '
                                  '${_formatDuration(attachment.duration!)}'
                              : attachment.evidenceType,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isSubmitting ? null : () => _removeAttachment(index),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFFF8AA3),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFF17212B),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFF334B61),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF295B84), Color(0xFF1F415E)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: const BoxDecoration(
                            color: Color(0xFF315573),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_alert_rounded,
                            color: Color(0xFFA9DBFF),
                          ),
                        ),
                        const SizedBox(width: 13),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Report Incident',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Send facts and evidence to your Supervisor.',
                                style: TextStyle(
                                  color: Color(0xFFBBD5E8),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Incident type',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildIncidentType(),
                  const SizedBox(height: 18),
                  const Text(
                    'Where did it happen?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildTextField(
                    controller: _locationController,
                    label: 'Location or zone',
                    hint: 'For example: Exam Room B, Gate C',
                    maxLines: 1,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter the location or zone.';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'When did it happen?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Material(
                    color: _surface,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: _isSubmitting ? null : _pickHappenedAt,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFF334B61),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.event_available_rounded,
                              color: _accent,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Date and time',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _formatDateTime(_happenedAt),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.edit_calendar_rounded,
                              color: _muted,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildAttachments(),
                  const SizedBox(height: 20),
                  const Text(
                    'What happened?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildTextField(
                    controller: _detailsController,
                    label: 'Incident details',
                    hint: 'Explain what happened and what direction you need.',
                    maxLines: 5,
                    validator: (value) {
                      if (value == null || value.trim().length < 10) {
                        return 'Explain the incident using at least 10 characters.';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 22),
                  if (_uploadStatus != null) ...[
                    Text(
                      _uploadStatus!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed:
                          _isSubmitting || _isRecording ? null : _submitRequest,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: const Color(0xFF0D2B40),
                        disabledBackgroundColor: const Color(0xFF36516B),
                        disabledForegroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        _isSubmitting ? 'Sending…' : 'Send to Supervisor',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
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
