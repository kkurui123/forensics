import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_store.dart';

class NotificationControlsScreen extends StatefulWidget {
  const NotificationControlsScreen({super.key});

  @override
  State<NotificationControlsScreen> createState() =>
      _NotificationControlsScreenState();
}

class _NotificationControlsScreenState
    extends State<NotificationControlsScreen> {
  bool _isLoading = true;

  bool _messageNotifications = true;
  bool _notificationSound = true;
  bool _hideMessagePreviews = false;

  List<Map<String, dynamic>> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadScreen();
  }

  Future<void> _loadScreen() async {
    final preferences = await SharedPreferences.getInstance();

    final notifications = await NotificationStore.getNotifications();

    if (!mounted) {
      return;
    }

    setState(() {
      _messageNotifications =
          preferences.getBool('message_notifications') ?? true;
      _notificationSound = preferences.getBool('notification_sound') ?? true;
      _hideMessagePreviews =
          preferences.getBool('hide_message_previews') ?? false;

      _notifications = notifications;
      _isLoading = false;
    });
  }

  Future<void> _savePreference(
    String key,
    bool value,
  ) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setBool(
      key,
      value,
    );
  }

  Future<void> _clearNotifications() async {
    await NotificationStore.clearNotifications();

    if (!mounted) {
      return;
    }

    setState(() {
      _notifications = [];
    });
  }

  String _formatTime(String value) {
    final time = DateTime.tryParse(value)?.toLocal();

    if (time == null) {
      return '';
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

    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final period = time.hour < 12 ? 'AM' : 'PM';

    return '${time.day} ${months[time.month - 1]} ${time.year}, '
        '${hour12.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')} $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEFF6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E88E5),
        foregroundColor: Colors.white,
        title: const Text('Notifications'),
        actions: [
          if (_notifications.isNotEmpty)
            IconButton(
              tooltip: 'Clear notifications',
              onPressed: _clearNotifications,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF1E88E5),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_notifications.isEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 44,
                          color: Color(0xFF1E88E5),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No notifications yet',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF263238),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Zone-change messages from your Supervisor '
                          'will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF78909C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  for (final notification in _notifications)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE3F2FD),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.swap_horiz_rounded,
                              color: Color(0xFF1E88E5),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notification['title']?.toString() ??
                                      'Zone changed',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF263238),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  notification['message']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: Color(0xFF455A64),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _formatTime(
                                    notification['created_at']?.toString() ??
                                        '',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF90A4AE),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                _NotificationCard(
                  title: 'Message notifications',
                  subtitle: 'Show alerts when new messages arrive',
                  value: _messageNotifications,
                  onChanged: (value) {
                    setState(() {
                      _messageNotifications = value;
                    });

                    _savePreference(
                      'message_notifications',
                      value,
                    );
                  },
                ),
                _NotificationCard(
                  title: 'Notification sound',
                  subtitle: 'Play a sound for supported alerts',
                  value: _notificationSound,
                  onChanged: (value) {
                    setState(() {
                      _notificationSound = value;
                    });

                    _savePreference(
                      'notification_sound',
                      value,
                    );
                  },
                ),
                _NotificationCard(
                  title: 'Hide message previews',
                  subtitle: 'Do not show message content in alerts',
                  value: _hideMessagePreviews,
                  onChanged: (value) {
                    setState(() {
                      _hideMessagePreviews = value;
                    });

                    _savePreference(
                      'hide_message_previews',
                      value,
                    );
                  },
                ),
              ],
            ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: SwitchListTile(
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF263238),
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF78909C),
            ),
          ),
          value: value,
          activeThumbColor: const Color(0xFF1E88E5),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
