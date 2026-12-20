import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class GuardSupervisorChatScreen extends StatefulWidget {
  const GuardSupervisorChatScreen({
    super.key,
    required this.user,
  });

  final Map<String, dynamic> user;

  @override
  State<GuardSupervisorChatScreen> createState() =>
      _GuardSupervisorChatScreenState();
}

class _GuardSupervisorChatScreenState extends State<GuardSupervisorChatScreen> {
  static const Color _background = Color(0xFF17212B);
  static const Color _surface = Color(0xFF243447);
  static const Color _border = Color(0xFF334B61);
  static const Color _accent = Color(0xFF64B5F6);
  static const Color _muted = Color(0xFFAFC2D3);

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _contacts = [];
  List<Map<String, dynamic>> _messages = [];

  Map<String, dynamic>? _selectedContact;
  Map<String, dynamic>? _pendingAttachment;

  bool _isLoadingContacts = true;
  bool _isLoadingMessages = false;
  bool _isSending = false;
  bool _isUploading = false;
  bool _hasMarkedRead = false;

  String? _errorMessage;

  Timer? _pollTimer;

  String get currentUserId => widget.user['id']?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _isLoadingContacts = true;
      _errorMessage = null;
    });

    try {
      final contacts = await ApiService.instance.getMessageContacts();

      if (!mounted) {
        return;
      }

      setState(() {
        _contacts = contacts;
        _isLoadingContacts = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoadingContacts = false;
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not load Supervisors. Please try again.';
      });
    }
  }

  Future<void> _openContact(
    Map<String, dynamic> contact,
  ) async {
    _pollTimer?.cancel();

    setState(() {
      _selectedContact = contact;
      _messages = [];
      _pendingAttachment = null;
      _hasMarkedRead = false;
      _isLoadingMessages = true;
    });

    await _loadMessages();

    _pollTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _loadMessages(quiet: true),
    );
  }

  void _closeContact() {
    _pollTimer?.cancel();

    setState(() {
      _selectedContact = null;
      _messages = [];
      _pendingAttachment = null;
    });
  }

  Future<void> _loadMessages({
    bool quiet = false,
  }) async {
    final contact = _selectedContact;

    if (contact == null) {
      return;
    }

    if (!quiet) {
      setState(() {
        _isLoadingMessages = true;
      });
    }

    try {
      final otherUserId = contact['id']?.toString() ?? '';

      final messages = await ApiService.instance.getDirectConversation(
        otherUserId,
      );

      if (!_hasMarkedRead) {
        _hasMarkedRead = true;

        try {
          await ApiService.instance.markDirectInboxRead();
        } catch (_) {
          _hasMarkedRead = false;
        }
      }

      if (!mounted || _selectedContact?['id'] != contact['id']) {
        return;
      }

      setState(() {
        _messages = messages;
        _isLoadingMessages = false;
      });

      _scrollToBottom();
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoadingMessages = false;

        if (!quiet) {
          _errorMessage = error is ApiException
              ? error.message
              : 'Could not load this conversation.';
        }
      });
    }
  }

  Future<void> _showAttachmentOptions() async {
    if (_selectedContact == null || _isUploading || _isSending) {
      return;
    }

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded, color: _accent),
                title: const Text(
                  'Take a photo',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => Navigator.of(sheetContext).pop('camera'),
              ),
              ListTile(
                leading:
                    const Icon(Icons.photo_library_rounded, color: _accent),
                title: const Text(
                  'Choose from gallery',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => Navigator.of(sheetContext).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.attach_file_rounded, color: _accent),
                title: const Text(
                  'Choose a file',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'PDF, DOC, DOCX, ZIP, or text',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
                onTap: () => Navigator.of(sheetContext).pop('file'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (choice == null) {
      return;
    }

    if (choice == 'camera' || choice == 'gallery') {
      await _pickPhoto(
        choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      return;
    }

    await _pickFile();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 1600,
      );

      if (picked == null) {
        return;
      }

      await _uploadAttachment(
        path: picked.path,
        contentType: picked.mimeType,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the camera or gallery.')),
      );
    }
  }

  Future<void> _pickFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'zip',
          'txt',
          'jpg',
          'jpeg',
          'png',
          'webp',
        ],
      );

      if (file == null || file.path == null) {
        return;
      }

      await _uploadAttachment(
        path: file.path!,
        contentType: null,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
    }
  }

  Future<void> _uploadAttachment({
    required String path,
    String? contentType,
  }) async {
    setState(() {
      _isUploading = true;
    });

    try {
      final result = await ApiService.instance.uploadMessageAttachment(
        filePath: path,
        contentType: contentType,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _pendingAttachment = result;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message =
          error is ApiException ? error.message : 'Could not upload the file.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  Future<void> _sendMessage() async {
    final contact = _selectedContact;
    final text = _messageController.text.trim();
    final attachment = _pendingAttachment;

    if (contact == null ||
        (text.isEmpty && attachment == null) ||
        _isSending ||
        _isUploading) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      await ApiService.instance.sendDirectMessage(
        recipientId: contact['id'].toString(),
        message: text,
        attachmentUrl: attachment?['file_url']?.toString(),
        attachmentName: attachment?['file_name']?.toString(),
        attachmentType: attachment?['file_type']?.toString(),
        attachmentSize: attachment?['file_size'] is int
            ? attachment!['file_size'] as int
            : int.tryParse(attachment?['file_size']?.toString() ?? ''),
      );

      _messageController.clear();

      if (mounted) {
        setState(() {
          _pendingAttachment = null;
        });
      }

      await _loadMessages(quiet: true);
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message =
          error is ApiException ? error.message : 'Could not send the message.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }

      _scrollController.jumpTo(
        _scrollController.position.maxScrollExtent,
      );
    });
  }

  String _initial(String name) {
    final clean = name.trim();

    return clean.isEmpty ? 'S' : clean[0].toUpperCase();
  }

  String _timeLabel(dynamic raw) {
    final parsed = DateTime.tryParse(raw?.toString() ?? '');

    if (parsed == null) {
      return '';
    }

    final local = parsed.toLocal();

    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  String _formatSize(dynamic value) {
    final bytes =
        value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

    if (bytes <= 0) {
      return '';
    }

    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final contact = _selectedContact;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _surface,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (contact == null) {
              Navigator.of(context).pop();
            } else {
              _closeContact();
            }
          },
        ),
        title: contact == null
            ? const Text(
                'Message Supervisor',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (contact['full_name'] ?? 'Supervisor').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Supervisor',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
      ),
      body: contact == null ? _buildContacts() : _buildConversation(contact),
    );
  }

  Widget _buildContacts() {
    if (_isLoadingContacts) {
      return const Center(
        child: CircularProgressIndicator(color: _accent),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 42, color: _accent),
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _loadContacts,
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_contacts.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No Supervisor is available right now.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 15),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: _accent,
      backgroundColor: _surface,
      onRefresh: _loadContacts,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _contacts.length,
        itemBuilder: (context, index) {
          final contact = _contacts[index];
          final name = (contact['full_name'] ?? 'Supervisor').toString();
          final zone = (contact['zone'] ?? '').toString();

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFF315573),
                child: Text(
                  _initial(name),
                  style: const TextStyle(
                    color: Color(0xFFA9DBFF),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                zone.isEmpty ? 'Supervisor' : zone,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: _muted,
              ),
              onTap: () => _openContact(contact),
            ),
          );
        },
      ),
    );
  }

  Widget _buildConversation(Map<String, dynamic> contact) {
    return Column(
      children: [
        Expanded(
          child: _isLoadingMessages
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : _messages.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No messages yet. Send a message or a photo '
                          'to your Supervisor.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _muted,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        return _buildMessageBubble(_messages[index]);
                      },
                    ),
        ),
        if (_pendingAttachment != null) _buildPendingAttachment(),
        _buildComposer(),
      ],
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final senderId = message['sender_id']?.toString() ?? '';
    final isMine = senderId == currentUserId;
    final text = (message['message'] ?? '').toString().trim();
    final attachmentUrl = (message['attachment_url'] ?? '').toString();
    final attachmentName = (message['attachment_name'] ?? '').toString();
    final attachmentType = (message['attachment_type'] ?? '').toString();
    final attachmentSize = message['attachment_size'];

    final isImage = attachmentType.startsWith('image/');
    final showText = text.isNotEmpty && text != attachmentName;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        decoration: BoxDecoration(
          color: isMine ? const Color(0xFF2B5273) : _surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMine ? 16 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (attachmentUrl.isNotEmpty && isImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  attachmentUrl,
                  width: 220,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) {
                      return child;
                    }

                    return const SizedBox(
                      width: 220,
                      height: 150,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _accent,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stack) {
                    return const SizedBox(
                      width: 220,
                      height: 80,
                      child: Center(
                        child: Icon(Icons.broken_image_rounded, color: _muted),
                      ),
                    );
                  },
                ),
              ),
            if (attachmentUrl.isNotEmpty && !isImage)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D2C3A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.insert_drive_file_rounded, color: _accent),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            attachmentName.isEmpty
                                ? 'Attachment'
                                : attachmentName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_formatSize(attachmentSize).isNotEmpty)
                            Text(
                              _formatSize(attachmentSize),
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (attachmentUrl.isNotEmpty && (isImage || showText))
              const SizedBox(height: 6),
            if (showText)
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              _timeLabel(message['created_at']),
              style: const TextStyle(color: _muted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingAttachment() {
    final attachment = _pendingAttachment!;
    final type = (attachment['file_type'] ?? '').toString();
    final name = (attachment['file_name'] ?? 'Attachment').toString();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Icon(
            type.startsWith('image/')
                ? Icons.image_rounded
                : Icons.insert_drive_file_rounded,
            color: _accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _formatSize(attachment['file_size']),
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove attachment',
            onPressed: () {
              setState(() {
                _pendingAttachment = null;
              });
            },
            icon: const Icon(Icons.close_rounded, color: _muted),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        color: _surface,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Attach a photo or file',
              onPressed:
                  _isUploading || _isSending ? null : _showAttachmentOptions,
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _accent,
                      ),
                    )
                  : const Icon(Icons.attach_file_rounded, color: _accent),
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                enabled: !_isSending,
                maxLines: 4,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                cursorColor: _accent,
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Write a message…',
                  hintStyle: const TextStyle(color: _muted, fontSize: 14),
                  filled: true,
                  fillColor: const Color(0xFF1D2C3A),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: _accent),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _isSending ? null : _sendMessage,
              style: IconButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
              ),
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
