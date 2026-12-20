import 'dart:typed_data';

import 'package:file_picker/file_picker.dart' as file_picker;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class SupervisorForwardIncidentScreen extends StatefulWidget {
  const SupervisorForwardIncidentScreen({
    super.key,
    required this.incident,
  });

  final Map<String, dynamic> incident;

  @override
  State<SupervisorForwardIncidentScreen> createState() =>
      _SupervisorForwardIncidentScreenState();
}

class _SupervisorForwardIncidentScreenState
    extends State<SupervisorForwardIncidentScreen> {
  final TextEditingController _evidenceNoteController = TextEditingController();

  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _forensicOfficers = [];
  List<Map<String, dynamic>> _evidence = [];
  final List<_PendingEvidence> _pendingEvidence = [];

  String? _selectedForensicOfficerId;

  bool _isLoadingOfficers = true;
  bool _isLoadingEvidence = true;
  bool _isUploadingEvidence = false;
  bool _isForwarding = false;

  String? _errorMessage;
  String? _evidenceError;

  String get _incidentId => widget.incident['id'].toString();

  @override
  void initState() {
    super.initState();
    _loadForensicOfficers();
    _loadEvidence();
  }

  @override
  void dispose() {
    _evidenceNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadForensicOfficers() async {
    setState(() {
      _isLoadingOfficers = true;
      _errorMessage = null;
    });

    try {
      final officers = await ApiService.instance.getForensicOfficers();

      if (!mounted) {
        return;
      }

      setState(() {
        _forensicOfficers = officers;
        _isLoadingOfficers = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not load Forensic Officers.';

      setState(() {
        _errorMessage = message;
        _isLoadingOfficers = false;
      });
    }
  }

  Future<void> _loadEvidence() async {
    setState(() {
      _isLoadingEvidence = true;
      _evidenceError = null;
    });

    try {
      final evidence =
          await ApiService.instance.getSupervisorIncidentEvidence(_incidentId);

      if (!mounted) {
        return;
      }

      setState(() {
        _evidence = evidence;
        _isLoadingEvidence = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _evidenceError = error is ApiException
            ? error.message
            : 'Could not load incident evidence.';
        _isLoadingEvidence = false;
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 2200,
      );

      if (file == null) {
        return;
      }

      final bytes = await file.readAsBytes();
      _addPendingFile(
        name: file.name,
        bytes: bytes,
        evidenceType: 'PHOTO',
      );
    } catch (error) {
      _showMessage('Could not select the photo.');
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final file = await _imagePicker.pickVideo(
        source: source,
        maxDuration: const Duration(minutes: 5),
      );

      if (file == null) {
        return;
      }

      final bytes = await file.readAsBytes();
      _addPendingFile(
        name: file.name,
        bytes: bytes,
        evidenceType: 'VIDEO',
      );
    } catch (error) {
      _showMessage('Could not select the video.');
    }
  }

  Future<void> _pickDocuments() async {
    try {
      final files = await file_picker.FilePicker.pickFiles();

      if (files.isEmpty) {
        return;
      }

      for (final file in files) {
        final bytes = await file.readAsBytes();

        if (bytes.isEmpty) {
          continue;
        }

        _addPendingFile(
          name: file.name,
          bytes: bytes,
          evidenceType: _evidenceTypeForFile(file.name),
        );
      }
    } catch (error) {
      _showMessage('Could not select the documents.');
    }
  }

  void _addPendingFile({
    required String name,
    required Uint8List bytes,
    required String evidenceType,
  }) {
    if (bytes.isEmpty) {
      _showMessage('The selected file is empty.');
      return;
    }

    if (bytes.length > 25 * 1024 * 1024) {
      _showMessage('Each attachment must be smaller than 25 MB.');
      return;
    }

    if (_pendingEvidence.length >= 8) {
      _showMessage('You can attach up to 8 files at once.');
      return;
    }

    setState(() {
      _pendingEvidence.add(
        _PendingEvidence(
          name: name,
          bytes: bytes,
          evidenceType: evidenceType,
        ),
      );
      _evidenceError = null;
    });
  }

  Future<void> _uploadEvidence() async {
    if (_pendingEvidence.isEmpty || _isUploadingEvidence) {
      return;
    }

    setState(() {
      _isUploadingEvidence = true;
      _evidenceError = null;
    });

    final note = _evidenceNoteController.text.trim();
    var uploaded = 0;

    try {
      for (final item in _pendingEvidence) {
        await ApiService.instance.uploadSupervisorIncidentEvidence(
          incidentId: _incidentId,
          fileName: item.name,
          bytes: item.bytes,
          evidenceType: item.evidenceType,
          description: note.isEmpty ? null : note,
        );

        uploaded += 1;
      }

      if (!mounted) {
        return;
      }

      _pendingEvidence.clear();
      _evidenceNoteController.clear();

      await _loadEvidence();

      if (!mounted) {
        return;
      }

      _showMessage(
        uploaded == 1
            ? 'Evidence uploaded successfully.'
            : '$uploaded evidence files uploaded successfully.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _evidenceError = error is ApiException
            ? error.message
            : 'Could not upload the selected evidence.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingEvidence = false;
        });
      }
    }
  }

  Future<void> _forwardIncident() async {
    if (_isForwarding) {
      return;
    }

    final forensicOfficerId = _selectedForensicOfficerId;

    if (forensicOfficerId == null || forensicOfficerId.isEmpty) {
      setState(() {
        _errorMessage = 'Choose a Forensic Officer.';
      });
      return;
    }

    if (_pendingEvidence.isNotEmpty) {
      setState(() {
        _evidenceError =
            'Upload the selected evidence before forwarding the incident.';
      });
      return;
    }

    setState(() {
      _isForwarding = true;
      _errorMessage = null;
    });

    try {
      await ApiService.instance.forwardIncident(
        _incidentId,
        forensicOfficerId,
      );

      if (!mounted) {
        return;
      }

      _showMessage('Incident forwarded successfully.');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not forward the incident.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isForwarding = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = (widget.incident['status'] ?? 'REPORTED').toString();

    final canForward = !_isForwarding &&
        !_isUploadingEvidence &&
        _pendingEvidence.isEmpty &&
        _forensicOfficers.isNotEmpty;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colors.surface,
        title: const Text(
          'Incident Review',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh evidence',
            onPressed: _isUploadingEvidence ? null : _loadEvidence,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
        children: [
          _IncidentHero(
            incident: widget.incident,
            status: status,
          ),
          const SizedBox(height: 18),
          _StepHeader(
            step: '01',
            title: 'Evidence on file',
            subtitle: 'Files already submitted for this incident.',
          ),
          const SizedBox(height: 10),
          _SurfaceCard(
            child: _EvidenceSection(
              isLoading: _isLoadingEvidence,
              error: _evidenceError,
              evidence: _evidence,
              onRetry: _loadEvidence,
            ),
          ),
          const SizedBox(height: 20),
          _StepHeader(
            step: '02',
            title: 'Add Supervisor evidence',
            subtitle: 'Attach photos, videos, documents, or audio.',
          ),
          const SizedBox(height: 10),
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 2.55,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    _ModernAttachButton(
                      icon: Icons.photo_camera_outlined,
                      label: 'Camera',
                      onTap: _isUploadingEvidence
                          ? null
                          : () => _pickPhoto(ImageSource.camera),
                    ),
                    _ModernAttachButton(
                      icon: Icons.photo_library_outlined,
                      label: 'Gallery',
                      onTap: _isUploadingEvidence
                          ? null
                          : () => _pickPhoto(ImageSource.gallery),
                    ),
                    _ModernAttachButton(
                      icon: Icons.videocam_outlined,
                      label: 'Video',
                      onTap: _isUploadingEvidence
                          ? null
                          : () => _pickVideo(ImageSource.gallery),
                    ),
                    _ModernAttachButton(
                      icon: Icons.attach_file_rounded,
                      label: 'Files',
                      onTap: _isUploadingEvidence ? null : _pickDocuments,
                    ),
                  ],
                ),
                if (_pendingEvidence.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        'Pending attachments',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_pendingEvidence.length}/8',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var index = 0;
                      index < _pendingEvidence.length;
                      index++) ...[
                    _PendingEvidenceTile(
                      item: _pendingEvidence[index],
                      onRemove: _isUploadingEvidence
                          ? null
                          : () {
                              setState(() {
                                _pendingEvidence.removeAt(index);
                              });
                            },
                    ),
                    const SizedBox(height: 7),
                  ],
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _evidenceNoteController,
                  enabled: !_isUploadingEvidence,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'What do these attachments show?',
                    prefixIcon: const Padding(
                      padding: EdgeInsets.only(bottom: 40),
                      child: Icon(Icons.notes_rounded),
                    ),
                    filled: true,
                    fillColor: colors.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: colors.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.tonalIcon(
                    onPressed: _pendingEvidence.isEmpty || _isUploadingEvidence
                        ? null
                        : _uploadEvidence,
                    icon: _isUploadingEvidence
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_upload_outlined),
                    label: Text(
                      _isUploadingEvidence
                          ? 'Uploading evidence...'
                          : 'Upload ${_pendingEvidence.length} '
                              '${_pendingEvidence.length == 1 ? 'file' : 'files'}',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _StepHeader(
            step: '03',
            title: 'Assign Forensic Officer',
            subtitle: 'Choose who will investigate and submit the report.',
          ),
          const SizedBox(height: 10),
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isLoadingOfficers)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_forensicOfficers.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.person_off_outlined,
                          color: colors.onErrorContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No active Forensic Officer is available. '
                            'Ask the Admin to create one.',
                            style: TextStyle(
                              color: colors.onErrorContainer,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _selectedForensicOfficerId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Forensic Officer',
                      prefixIcon: const Icon(Icons.person_search_outlined),
                      filled: true,
                      fillColor: colors.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: _forensicOfficers.map((officer) {
                      final officerId = officer['id'].toString();
                      final officerName =
                          (officer['full_name'] ?? 'Forensic Officer')
                              .toString();

                      return DropdownMenuItem<String>(
                        value: officerId,
                        child: Text(
                          officerName,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _isForwarding
                        ? null
                        : (value) {
                            setState(() {
                              _selectedForensicOfficerId = value;
                              _errorMessage = null;
                            });
                          },
                  ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  _InlineMessage(
                    message: _errorMessage!,
                    color: colors.error,
                    icon: Icons.error_outline_rounded,
                  ),
                ],
                if (_pendingEvidence.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _InlineMessage(
                    message:
                        'Upload or remove pending attachments before forwarding.',
                    color: colors.error,
                    icon: Icons.info_outline_rounded,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
              top: BorderSide(
                color: colors.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          child: SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: canForward ? _forwardIncident : null,
              icon: _isForwarding
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isForwarding
                    ? 'Forwarding case...'
                    : 'Forward to Forensic Officer',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IncidentHero extends StatelessWidget {
  const _IncidentHero({
    required this.incident,
    required this.status,
  });

  final Map<String, dynamic> incident;
  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reason = (incident['reason'] ?? '').toString();
    final title = _extractLine(reason, 'Title') ??
        (incident['report_type'] ?? 'Incident').toString();
    final location = _extractLine(reason, 'Location');
    final priority = _extractLine(reason, 'Priority') ?? 'Normal';
    final style = _statusStyle(status, colors);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            colors.primary.withValues(alpha: 0.88),
            colors.tertiary,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.22),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.17),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(style.icon, color: Colors.white, size: 14),
                    const SizedBox(width: 5),
                    Text(
                      style.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  priority,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              height: 1.22,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (location != null && location.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    location,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _extractDetails(reason),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                height: 1.45,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.step,
    required this.title,
    required this.subtitle,
  });

  final String step;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 33,
          height: 33,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            step,
            style: TextStyle(
              color: colors.onPrimaryContainer,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: child,
    );
  }
}

class _EvidenceSection extends StatelessWidget {
  const _EvidenceSection({
    required this.isLoading,
    required this.error,
    required this.evidence,
    required this.onRetry,
  });

  final bool isLoading;
  final String? error;
  final List<Map<String, dynamic>> evidence;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null && evidence.isEmpty) {
      return _InlineError(message: error!, onRetry: onRetry);
    }

    if (evidence.isEmpty) {
      return const _NoEvidenceCard();
    }

    return Column(
      children: [
        for (final item in evidence) ...[
          _ExistingEvidenceTile(item: item),
          const SizedBox(height: 8),
        ],
        if (error != null) ...[
          const SizedBox(height: 4),
          _InlineMessage(
            message: error!,
            color: Theme.of(context).colorScheme.error,
            icon: Icons.error_outline_rounded,
          ),
        ],
      ],
    );
  }
}

class _ModernAttachButton extends StatelessWidget {
  const _ModernAttachButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: colors.primary),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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

class _PendingEvidenceTile extends StatelessWidget {
  const _PendingEvidenceTile({
    required this.item,
    required this.onRemove,
  });

  final _PendingEvidence item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(11, 7, 5, 7),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _iconForType(item.evidenceType),
              color: colors.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${item.evidenceType} · ${_formatBytes(item.bytes.length)}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove attachment',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ExistingEvidenceTile extends StatelessWidget {
  const _ExistingEvidenceTile({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = (item['evidence_type'] ?? 'FILE').toString();
    final name = (item['file_name'] ?? 'Evidence file').toString();
    final custody = (item['custody_status'] ?? 'SUBMITTED').toString();
    final uploadedAt =
        DateTime.tryParse((item['uploaded_at'] ?? '').toString())?.toLocal();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _iconForType(type),
              color: colors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$type · ${_custodyLabel(custody)}'
                  '${uploadedAt == null ? '' : ' · ${_shortDate(uploadedAt)}'}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'SECURED',
              style: TextStyle(
                color: colors.primary,
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoEvidenceCard extends StatelessWidget {
  const _NoEvidenceCard();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.folder_open_outlined,
              color: colors.primary,
              size: 23,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'No evidence attached yet',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Files uploaded by the Guard or added by you will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onErrorContainer),
          ),
          const SizedBox(height: 7),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: color,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _PendingEvidence {
  const _PendingEvidence({
    required this.name,
    required this.bytes,
    required this.evidenceType,
  });

  final String name;
  final Uint8List bytes;
  final String evidenceType;
}

class _StatusVisual {
  const _StatusVisual({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

_StatusVisual _statusStyle(String status, ColorScheme colors) {
  switch (status.toUpperCase()) {
    case 'REPORTED':
      return const _StatusVisual(
        label: 'REPORTED',
        icon: Icons.campaign_outlined,
      );
    case 'UNDER_REVIEW':
      return const _StatusVisual(
        label: 'UNDER REVIEW',
        icon: Icons.fact_check_outlined,
      );
    case 'EVIDENCE_REQUESTED':
      return const _StatusVisual(
        label: 'EVIDENCE NEEDED',
        icon: Icons.attach_file_rounded,
      );
    case 'EVIDENCE_RECEIVED':
      return const _StatusVisual(
        label: 'EVIDENCE RECEIVED',
        icon: Icons.inventory_2_outlined,
      );
    case 'FORWARDED':
      return const _StatusVisual(
        label: 'WITH FORENSICS',
        icon: Icons.science_outlined,
      );
    case 'REPORT_SUBMITTED':
      return const _StatusVisual(
        label: 'REPORT READY',
        icon: Icons.description_outlined,
      );
    case 'FURTHER_INVESTIGATION':
      return const _StatusVisual(
        label: 'FURTHER REVIEW',
        icon: Icons.manage_search_rounded,
      );
    case 'CLOSED':
      return const _StatusVisual(
        label: 'CLOSED',
        icon: Icons.check_circle_outline_rounded,
      );
    case 'ESCALATED':
      return const _StatusVisual(
        label: 'ESCALATED',
        icon: Icons.priority_high_rounded,
      );
    case 'REJECTED':
      return const _StatusVisual(
        label: 'REJECTED',
        icon: Icons.cancel_outlined,
      );
    default:
      return _StatusVisual(
        label: status.replaceAll('_', ' ').toUpperCase(),
        icon: Icons.report_outlined,
      );
  }
}

String? _extractLine(String text, String label) {
  final match = RegExp(
    '^$label:\\s*(.+)\$',
    caseSensitive: false,
    multiLine: true,
  ).firstMatch(text);

  return match?.group(1)?.trim();
}

String _extractDetails(String reason) {
  final match = RegExp(
    r'Details:\s*([\s\S]+)',
    caseSensitive: false,
  ).firstMatch(reason);

  return match?.group(1)?.trim() ?? reason;
}

String _evidenceTypeForFile(String fileName) {
  final extension = fileName.split('.').last.toLowerCase();

  if (['jpg', 'jpeg', 'png', 'webp', 'heic'].contains(extension)) {
    return 'PHOTO';
  }
  if (['mp4', 'mov', 'mkv', 'webm'].contains(extension)) {
    return 'VIDEO';
  }
  if (['mp3', 'm4a', 'wav', 'aac', 'ogg'].contains(extension)) {
    return 'AUDIO';
  }
  if (extension == 'pdf') {
    return 'DOCUMENT';
  }

  return 'FILE';
}

IconData _iconForType(String type) {
  switch (type.toUpperCase()) {
    case 'PHOTO':
      return Icons.image_outlined;
    case 'VIDEO':
      return Icons.videocam_outlined;
    case 'AUDIO':
      return Icons.graphic_eq_rounded;
    case 'DOCUMENT':
      return Icons.description_outlined;
    default:
      return Icons.insert_drive_file_outlined;
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _shortDate(DateTime date) {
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

  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

String _custodyLabel(String value) {
  return value
      .toLowerCase()
      .split('_')
      .map((word) => word.isEmpty
          ? word
          : '${word.substring(0, 1).toUpperCase()}${word.substring(1)}')
      .join(' ');
}
