import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class DirectMessageScreen extends StatefulWidget {
  const DirectMessageScreen({
    super.key,
    required this.userId,
    required this.name,
    this.role,
  });

  final String userId;
  final String name;
  final String? role;

  @override
  State<DirectMessageScreen> createState() => _DirectMessageScreenState();
}

class _DirectMessageScreenState extends State<DirectMessageScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _messages = [];

  Map<String, dynamic>? _pendingAttachment;

  Timer? _pollTimer;
  bool _isLoading = true;
  bool _isSending = false;
  bool _isUploading = false;
  bool _hasMarkedRead = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadMessages(initial: true);
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadMessages(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({bool initial = false}) async {
    if (initial && _messages.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final messages = await ApiService.instance.getDirectConversation(
        widget.userId,
      );

      if (!mounted) {
        return;
      }

      final hadNewMessages = messages.length != _messages.length;

      setState(() {
        _messages = messages;
        _isLoading = false;
        _errorMessage = null;
      });

      if (!_hasMarkedRead) {
        _hasMarkedRead = true;

        try {
          await ApiService.instance.markDirectInboxRead();
        } catch (_) {
          _hasMarkedRead = false;
        }
      }

      if (hadNewMessages) {
        _scrollToBottom();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;

        if (_messages.isEmpty) {
          _errorMessage = error is ApiException
              ? error.message
              : 'Could not load this conversation.';
        }
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _showAttachmentOptions() async {
    if (_isUploading || _isSending) {
      return;
    }

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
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
                leading: const Icon(
                  Icons.photo_camera_rounded,
                  color: Color(0xFF1E88E5),
                ),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(sheetContext).pop('camera'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: Color(0xFF1E88E5),
                ),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.of(sheetContext).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.attach_file_rounded,
                  color: Color(0xFF1E88E5),
                ),
                title: const Text('Choose a file'),
                subtitle: const Text(
                  'PDF, DOC, DOCX, ZIP, or text',
                  style: TextStyle(fontSize: 12),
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
        const SnackBar(
          content: Text('Could not open the camera or gallery.'),
        ),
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
        const SnackBar(
          content: Text('Could not open the file picker.'),
        ),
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
    if (_isSending || _isUploading) {
      return;
    }

    final text = _messageController.text.trim();
    final attachment = _pendingAttachment;

    if (text.isEmpty && attachment == null) {
      return;
    }

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    try {
      await ApiService.instance.sendDirectMessage(
        recipientId: widget.userId,
        message: text,
        attachmentUrl: attachment?['file_url']?.toString(),
        attachmentName: attachment?['file_name']?.toString(),
        attachmentType: attachment?['file_type']?.toString(),
        attachmentSize: attachment?['file_size'] is int
            ? attachment!['file_size'] as int
            : int.tryParse(attachment?['file_size']?.toString() ?? ''),
      );

      if (!mounted) {
        return;
      }

      _messageController.clear();

      setState(() {
        _pendingAttachment = null;
      });

      await _loadMessages();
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

  String _formatTime(String value) {
    final parsed = DateTime.tryParse(value);

    if (parsed == null) {
      return '';
    }

    final local = parsed.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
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

  bool _isMine(Map<String, dynamic> message) {
    final isMineFlag = message['is_mine'];

    if (isMineFlag is bool) {
      return isMineFlag;
    }

    final senderId = (message['sender_id'] ?? '').toString();

    if (senderId.isEmpty) {
      return false;
    }

    return senderId != widget.userId;
  }

  Widget _buildBubble(
    Map<String, dynamic> message,
    String senderName,
  ) {
    final mine = _isMine(message);
    final text = (message['message'] ?? '').toString().trim();
    final attachmentUrl = (message['attachment_url'] ?? '').toString();
    final attachmentName = (message['attachment_name'] ?? '').toString();
    final attachmentType = (message['attachment_type'] ?? '').toString();
    final attachmentSize = message['attachment_size'];

    final isImage = attachmentType.startsWith('image/');
    final showText = text.isNotEmpty && text != attachmentName;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.76,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFF1E88E5) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
          border: mine ? null : Border.all(color: const Color(0xFFE3EDF5)),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  senderName,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E88E5),
                  ),
                ),
              ),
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
                          color: Color(0xFF1E88E5),
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stack) {
                    return const SizedBox(
                      width: 220,
                      height: 80,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: Color(0xFF90A4AE),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (attachmentUrl.isNotEmpty && !isImage)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: mine
                      ? Colors.white.withValues(alpha: 0.14)
                      : const Color(0xFFF3F9FE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.insert_drive_file_rounded,
                      color: mine ? Colors.white : const Color(0xFF1E88E5),
                    ),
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
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color:
                                  mine ? Colors.white : const Color(0xFF263238),
                            ),
                          ),
                          if (_formatSize(attachmentSize).isNotEmpty)
                            Text(
                              _formatSize(attachmentSize),
                              style: TextStyle(
                                fontSize: 11,
                                color: mine
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : const Color(0xFF78909C),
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
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: mine ? Colors.white : const Color(0xFF263238),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              _formatTime((message['created_at'] ?? '').toString()),
              style: TextStyle(
                fontSize: 10,
                color: mine
                    ? Colors.white.withValues(alpha: 0.8)
                    : const Color(0xFF90A4AE),
              ),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3EDF5)),
      ),
      child: Row(
        children: [
          Icon(
            type.startsWith('image/')
                ? Icons.image_rounded
                : Icons.insert_drive_file_rounded,
            color: const Color(0xFF1E88E5),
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
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF263238),
                  ),
                ),
                Text(
                  _formatSize(attachment['file_size']),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF78909C),
                  ),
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
            icon: const Icon(
              Icons.close_rounded,
              color: Color(0xFF78909C),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _messages.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF1E88E5)),
      );
    }

    if (_errorMessage != null && _messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 44,
                color: Color(0xFF90A4AE),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF546E7A)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _loadMessages(initial: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return const Center(
        child: Text(
          'No messages yet. Say hello.',
          style: TextStyle(color: Color(0xFF78909C)),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        final senderName = (message['sender_name'] ?? widget.name).toString();

        return _buildBubble(message, senderName);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F9FE),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if ((widget.role ?? '').isNotEmpty)
              Text(
                widget.role!,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: () => _loadMessages(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          if (_pendingAttachment != null) _buildPendingAttachment(),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFE3EDF5)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Attach a photo or file',
                    onPressed: _isUploading || _isSending
                        ? null
                        : _showAttachmentOptions,
                    icon: _isUploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF1E88E5),
                            ),
                          )
                        : const Icon(
                            Icons.attach_file_rounded,
                            color: Color(0xFF1E88E5),
                          ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: !_isSending,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Write a message',
                        filled: true,
                        fillColor: const Color(0xFFF3F9FE),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: Color(0xFFE3EDF5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: Color(0xFFE3EDF5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: Color(0xFF1E88E5),
                            width: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: FilledButton(
                      onPressed:
                          _isSending || _isUploading ? null : _sendMessage,
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(),
                        backgroundColor: const Color(0xFF1E88E5),
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 20),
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
}
