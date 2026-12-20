import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class NotificationStore {
  NotificationStore._();

  static const String _notificationsKey = 'securechat_notifications';
  static const int _maxNotifications = 50;

  // ---------------------------------------------------------
  // READ
  // ---------------------------------------------------------

  static Future<List<Map<String, dynamic>>> getNotifications() async {
    final preferences = await SharedPreferences.getInstance();

    final raw = preferences.getString(
      _notificationsKey,
    );

    if (raw == null || raw.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(raw);

      if (decoded is! List) {
        return [];
      }

      final notifications = decoded
          .whereType<Map>()
          .map<Map<String, dynamic>>(
            (item) => Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

      notifications.sort((a, b) {
        final left = a['created_at']?.toString() ?? '';
        final right = b['created_at']?.toString() ?? '';

        return right.compareTo(left);
      });

      return notifications;
    } catch (_) {
      return [];
    }
  }

  static Future<int> unreadCount() async {
    final notifications = await getNotifications();

    return notifications.where((item) {
      return item['is_read'] != true;
    }).length;
  }

  // ---------------------------------------------------------
  // ADD
  // ---------------------------------------------------------

  static Future<void> addNotification({
    required String title,
    required String message,
    required String type,
    String? id,
    String? incidentId,
    String? conversationId,
    String? senderId,
  }) async {
    final cleanTitle = title.trim();
    final cleanMessage = message.trim();

    if (cleanTitle.isEmpty && cleanMessage.isEmpty) {
      return;
    }

    final preferences = await SharedPreferences.getInstance();
    final notifications = await getNotifications();

    final notificationId = (id == null || id.trim().isEmpty)
        ? DateTime.now().microsecondsSinceEpoch.toString()
        : id.trim();

    final exists = notifications.any(
      (item) => item['id'] == notificationId,
    );

    if (exists) {
      return;
    }

    notifications.insert(0, {
      'id': notificationId,
      'title': cleanTitle,
      'message': cleanMessage,
      'type': type,
      'incident_id': incidentId,
      'conversation_id': conversationId,
      'sender_id': senderId,
      'created_at': DateTime.now().toIso8601String(),
      'is_read': false,
    });

    final limited = notifications.take(_maxNotifications).toList();

    await preferences.setString(
      _notificationsKey,
      jsonEncode(limited),
    );
  }

  static Future<void> addMessageNotification({
    required String messageId,
    required String title,
    required String message,
    String? conversationId,
    String? senderId,
  }) async {
    await addNotification(
      id: 'message_$messageId',
      title: title,
      message: message,
      type: 'MESSAGE',
      conversationId: conversationId,
      senderId: senderId,
    );
  }

  static Future<void> addEvidenceRequestNotification({
    required String requestId,
    required String message,
    String? incidentId,
  }) async {
    await addNotification(
      id: 'evidence_request_$requestId',
      title: 'Evidence requested',
      message: message,
      type: 'EVIDENCE_REQUEST',
      incidentId: incidentId,
    );
  }

  static Future<void> addIncidentUpdateNotification({
    required String incidentId,
    required String status,
    required String message,
  }) async {
    await addNotification(
      id: 'incident_${incidentId}_$status',
      title: 'Incident update',
      message: message,
      type: 'INCIDENT_UPDATE',
      incidentId: incidentId,
    );
  }

  // Kept for existing callers. Only call this after a real zone change
  // event, never by scanning old inbox messages.
  static Future<void> addZoneChangeNotification({
    required String title,
    required String message,
  }) async {
    await addNotification(
      title: title,
      message: message,
      type: 'ZONE_CHANGE',
    );
  }

  // ---------------------------------------------------------
  // READ STATE
  // ---------------------------------------------------------

  static Future<void> markAllRead() async {
    final preferences = await SharedPreferences.getInstance();
    final notifications = await getNotifications();

    if (notifications.isEmpty) {
      return;
    }

    final updated = notifications.map<Map<String, dynamic>>(
      (item) {
        final copy = Map<String, dynamic>.from(item);
        copy['is_read'] = true;

        return copy;
      },
    ).toList();

    await preferences.setString(
      _notificationsKey,
      jsonEncode(updated),
    );
  }

  static Future<void> markRead(
    String notificationId,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final notifications = await getNotifications();

    if (notifications.isEmpty) {
      return;
    }

    var changed = false;

    final updated = notifications.map<Map<String, dynamic>>(
      (item) {
        if (item['id'] != notificationId) {
          return item;
        }

        changed = true;

        final copy = Map<String, dynamic>.from(item);
        copy['is_read'] = true;

        return copy;
      },
    ).toList();

    if (!changed) {
      return;
    }

    await preferences.setString(
      _notificationsKey,
      jsonEncode(updated),
    );
  }

  static Future<void> removeNotification(
    String notificationId,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final notifications = await getNotifications();

    final updated = notifications
        .where(
          (item) => item['id'] != notificationId,
        )
        .toList();

    await preferences.setString(
      _notificationsKey,
      jsonEncode(updated),
    );
  }

  static Future<void> clearNotifications() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.remove(
      _notificationsKey,
    );
  }
}
