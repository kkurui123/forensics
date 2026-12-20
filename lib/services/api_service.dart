import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// A readable API error for display in the interface.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();

  static final ApiService instance = ApiService._();

  // Backend root URL. Do not append /api/v1.
  static const String baseUrl = 'https://securechat-dp0j.onrender.com';

  static const Duration _requestTimeout = Duration(seconds: 30);
  static const String _tokenKey = 'access_token';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final http.Client _client = http.Client();

  // ---------------------------------------------------------
  // URL HELPERS
  // ---------------------------------------------------------

  Uri _rootUri() {
    final root = baseUrl.trim().replaceFirst(
          RegExp(r'/+$'),
          '',
        );

    final parsed = Uri.tryParse(root);

    if (parsed == null ||
        parsed.scheme != 'https' ||
        parsed.host.isEmpty ||
        parsed.userInfo.isNotEmpty ||
        (parsed.path.isNotEmpty && parsed.path != '/') ||
        parsed.hasQuery ||
        parsed.hasFragment) {
      throw const ApiException(
        'Use your HTTPS backend root URL without /api/v1 or /docs.',
      );
    }

    return parsed;
  }

  Uri _uri(String path) {
    final root = _rootUri();
    final endpoint = path.startsWith('/') ? path : '/$path';

    return root.resolve(
      '/api/v1$endpoint',
    );
  }

  Uri get socketUri {
    return _rootUri().replace(
      scheme: 'wss',
      path: '/api/v1/ws',
    );
  }

  // ---------------------------------------------------------
  // TOKEN STORAGE
  // ---------------------------------------------------------

  Future<String?> getAccessToken() {
    return _storage.read(
      key: _tokenKey,
    );
  }

  Future<void> logout() {
    return _storage.delete(
      key: _tokenKey,
    );
  }

  // ---------------------------------------------------------
  // COMMON REQUEST HANDLING
  // ---------------------------------------------------------

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    if (authenticated) {
      final token = await getAccessToken();

      if (token == null || token.isEmpty) {
        throw const ApiException(
          'Please log in to continue.',
          statusCode: 401,
        );
      }

      headers['Authorization'] = 'Bearer $token';
    }

    final request = http.Request(
      method,
      _uri(path),
    );

    request.headers.addAll(headers);

    if (body != null) {
      request.body = jsonEncode(body);
    }

    late final http.Response response;

    try {
      response = await (() async {
        final streamedResponse = await _client.send(request);

        return http.Response.fromStream(
          streamedResponse,
        );
      })()
          .timeout(
        _requestTimeout,
      );
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to connect to the server. Check your internet '
        'connection and try again.',
      );
    }

    if (authenticated && response.statusCode == 401) {
      await logout();
    }

    dynamic data;

    if (response.body.trim().isNotEmpty) {
      try {
        data = jsonDecode(
          response.body,
        );
      } on FormatException {
        if (response.statusCode >= 400) {
          throw ApiException(
            _errorMessage(
              null,
              response.statusCode,
            ),
            statusCode: response.statusCode,
          );
        }

        throw ApiException(
          'The server returned an unexpected response '
          '(${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    throw ApiException(
      _errorMessage(
        data,
        response.statusCode,
      ),
      statusCode: response.statusCode,
    );
  }

  String _errorMessage(
    dynamic data,
    int statusCode,
  ) {
    final dynamic detail = data is Map ? data['detail'] : null;

    if (detail is String && detail.isNotEmpty) {
      return detail;
    }

    if (detail is List && detail.isNotEmpty) {
      return detail.map<String>((item) {
        if (item is! Map) {
          return 'Invalid input.';
        }

        final location = item['loc'];

        final field = location is List && location.isNotEmpty
            ? location.last.toString()
            : 'Input';

        final message = item['msg']?.toString() ?? 'Invalid value';

        return '$field: $message';
      }).join('\n');
    }

    switch (statusCode) {
      case 400:
        return 'Unable to process this request. Check your details.';
      case 401:
        return 'Your credentials are invalid or your session has '
            'expired. Please log in again.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'The requested resource was not found.';
      case 409:
        return 'The request conflicts with an existing record.';
      case 413:
        return 'The message or file is too large.';
      case 422:
        return 'Please check the information you entered.';
      case 429:
        return 'Too many requests. Please wait and try again.';
      case 500:
        return 'The server encountered an error. Please check '
            'the backend logs.';
      case 501:
        return 'This feature has not been implemented on the server.';
      case 502:
      case 503:
      case 504:
        return 'The service is temporarily unavailable. '
            'Please try again.';
      default:
        return 'Request failed ($statusCode). Please try again.';
    }
  }

  Map<String, dynamic> _asObject(dynamic data) {
    if (data is! Map) {
      throw const ApiException(
        'The server returned an unexpected response format.',
      );
    }

    return Map<String, dynamic>.from(
      data,
    );
  }

  List<Map<String, dynamic>> _asObjectList(
    dynamic data,
  ) {
    if (data is! List) {
      throw const ApiException(
        'The server returned an unexpected list format.',
      );
    }

    return data.map<Map<String, dynamic>>(
      (item) {
        return _asObject(
          item,
        );
      },
    ).toList();
  }

  // ---------------------------------------------------------
  // GUARD REGISTRATION
  // ---------------------------------------------------------

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String zone,
    required String password,
    required String confirmPassword,
  }) async {
    await _request(
      'POST',
      '/auth/register',
      body: {
        'full_name': fullName.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'zone': zone,
        'password': password,
        'confirm_password': confirmPassword,
      },
    );
  }

  // ---------------------------------------------------------
  // LOGIN
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
    required String expectedRole,
  }) async {
    await logout();

    final data = _asObject(
      await _request(
        'POST',
        '/auth/login',
        body: {
          'identifier': identifier.trim(),
          'password': password,
        },
      ),
    );

    final rawUser = data['user'];
    final accessToken = data['access_token'];

    if (rawUser is! Map || accessToken is! String || accessToken.isEmpty) {
      throw const ApiException(
        'The server returned an invalid login response.',
      );
    }

    final user = Map<String, dynamic>.from(
      rawUser,
    );
    final actualRole = user['role'];

    const supportedRoles = {
      'GUARD',
      'SUPERVISOR',
      'FORENSIC_OFFICER',
      'ADMIN',
    };

    if (!supportedRoles.contains(
      actualRole,
    )) {
      throw const ApiException(
        'This account has an unsupported role.',
      );
    }

    if (actualRole != expectedRole.toUpperCase()) {
      throw ApiException(
        'This is a ${actualRole.toString().toLowerCase()} account. '
        'Return to role selection and choose the correct role.',
      );
    }

    await _storage.write(
      key: _tokenKey,
      value: accessToken,
    );

    return user;
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    return _asObject(
      await _request(
        'GET',
        '/auth/me',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // GUARD DIRECTORY
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getGuards({
    String search = '',
  }) async {
    final query = Uri.encodeQueryComponent(
      search.trim(),
    );

    return _asObjectList(
      await _request(
        'GET',
        '/guards?q=$query',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // CONVERSATIONS
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> openConversation(
    String guardId,
  ) async {
    return _asObject(
      await _request(
        'POST',
        '/conversations',
        authenticated: true,
        body: {
          'guard_id': guardId,
        },
      ),
    );
  }

  Future<void> registerEncryptionPublicKey(
    String publicKey,
  ) async {
    await _request(
      'POST',
      '/encryption-key',
      authenticated: true,
      body: {
        'public_key': publicKey,
      },
    );
  }

  Future<String?> getGuardEncryptionPublicKey(
    String guardId,
  ) async {
    final id = Uri.encodeComponent(
      guardId,
    );

    final data = _asObject(
      await _request(
        'GET',
        '/guards/$id/encryption-key',
        authenticated: true,
      ),
    );

    final value = data['public_key'];

    if (value == null) {
      return null;
    }

    if (value is! String) {
      throw const ApiException(
        'The server returned an invalid encryption key.',
      );
    }

    return value;
  }

  Future<List<Map<String, dynamic>>> getConversations() async {
    return _asObjectList(
      await _request(
        'GET',
        '/conversations',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // UNREAD MESSAGES
  // ---------------------------------------------------------

  Future<Map<String, int>> getUnreadCounts() async {
    final rows = _asObjectList(
      await _request(
        'GET',
        '/conversations/unread-counts',
        authenticated: true,
      ),
    );

    final counts = <String, int>{};

    for (final row in rows) {
      final conversationId = row['conversation_id']?.toString() ?? '';
      final unreadCount = row['unread_count'];

      if (conversationId.isEmpty) {
        continue;
      }

      counts[conversationId] = unreadCount is int ? unreadCount : 0;
    }

    return counts;
  }

  Future<Map<String, dynamic>> markConversationRead(
    String conversationId,
  ) async {
    final id = Uri.encodeComponent(
      conversationId,
    );

    return _asObject(
      await _request(
        'POST',
        '/conversations/$id/mark-read',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // MESSAGE HISTORY
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getMessages(
    String conversationId, {
    String? beforeId,
    int limit = 30,
  }) async {
    if (limit < 1 || limit > 100) {
      throw const ApiException(
        'Message limit must be between 1 and 100.',
      );
    }

    final id = Uri.encodeComponent(
      conversationId,
    );

    final queryParameters = <String, String>{
      'limit': limit.toString(),
    };

    if (beforeId != null && beforeId.isNotEmpty) {
      queryParameters['before_id'] = beforeId;
    }

    final uri = _uri(
      '/conversations/$id/messages',
    ).replace(
      queryParameters: queryParameters,
    );

    final token = await getAccessToken();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Please log in to continue.',
        statusCode: 401,
      );
    }

    final headers = <String, String>{
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    late final http.Response response;

    try {
      response = await http
          .get(
            uri,
            headers: headers,
          )
          .timeout(
            _requestTimeout,
          );
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to connect to the server. Check your internet '
        'connection and try again.',
      );
    }

    dynamic data;

    if (response.body.trim().isNotEmpty) {
      try {
        data = jsonDecode(
          response.body,
        );
      } on FormatException {
        throw ApiException(
          _errorMessage(
            null,
            response.statusCode,
          ),
          statusCode: response.statusCode,
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return _asObjectList(
        data,
      );
    }

    throw ApiException(
      _errorMessage(
        data,
        response.statusCode,
      ),
      statusCode: response.statusCode,
    );
  }

  // ---------------------------------------------------------
  // ENCRYPTED TEXT
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> sendEncryptedText(
    String conversationId,
    String clientMessageId,
    String ciphertext,
  ) async {
    if (ciphertext.isEmpty) {
      throw const ApiException(
        'The encrypted message cannot be empty.',
      );
    }

    final id = Uri.encodeComponent(
      conversationId,
    );

    return _asObject(
      await _request(
        'POST',
        '/conversations/$id/messages',
        authenticated: true,
        body: {
          'client_message_id': clientMessageId,
          'kind': 'TEXT',
          'ciphertext': ciphertext,
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // WEBSOCKET AUTHENTICATION
  // ---------------------------------------------------------

  Future<String> getSocketToken() async {
    final data = _asObject(
      await _request(
        'POST',
        '/ws-token',
        authenticated: true,
      ),
    );

    final socketToken = data['token'];

    if (socketToken is! String || socketToken.isEmpty) {
      throw const ApiException(
        'The server returned an invalid connection token.',
      );
    }

    return socketToken;
  }

  // ---------------------------------------------------------
  // HEALTH CHECK
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> checkHealth() async {
    return _asObject(
      await _request(
        'GET',
        '/health/ready',
      ),
    );
  }

  Future<String> uploadProfilePhoto(
    String filePath,
  ) async {
    final token = await getAccessToken();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Please log in to continue.',
        statusCode: 401,
      );
    }

    final request = http.MultipartRequest(
      'POST',
      _uri(
        '/me/profile-photo',
      ),
    );

    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';

    final photoFile = await http.MultipartFile.fromPath(
      'photo',
      filePath,
      filename: 'profile_${DateTime.now().millisecondsSinceEpoch}.jpg',
      contentType: MediaType(
        'image',
        'jpeg',
      ),
    );

    request.files.add(photoFile);

    late final http.StreamedResponse response;

    try {
      response = await request.send().timeout(
            _requestTimeout,
          );
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to connect to the server. Check your internet '
        'connection and try again.',
      );
    }

    final body = await response.stream.bytesToString();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      dynamic data;

      if (body.trim().isNotEmpty) {
        try {
          data = jsonDecode(
            body,
          );
        } on FormatException {
          data = null;
        }
      }

      throw ApiException(
        _errorMessage(
          data,
          response.statusCode,
        ),
        statusCode: response.statusCode,
      );
    }

    dynamic data;

    try {
      data = jsonDecode(
        body,
      );
    } on FormatException {
      throw const ApiException(
        'The server returned an unexpected response format.',
      );
    }

    final result = _asObject(data);

    final photoUrl = result['profile_photo_url'];

    if (photoUrl is! String || photoUrl.isEmpty) {
      throw const ApiException(
        'The server did not return the updated profile photo.',
      );
    }

    return photoUrl;
  }

  // ---------------------------------------------------------
  // INCIDENTS
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> createIncident({
    required String reportType,
    String? conversationId,
    String? reportedGuardId,
    required String reason,
  }) async {
    final trimmedReason = reason.trim();

    final title = trimmedReason.length > 160
        ? trimmedReason.substring(0, 160)
        : trimmedReason;

    final body = <String, dynamic>{
      'report_type': reportType,
      'title': title,
      'description': trimmedReason,
      'priority': 'MEDIUM',
    };

    if (conversationId != null && conversationId.isNotEmpty) {
      body['conversation_id'] = conversationId;
    }

    if (reportedGuardId != null && reportedGuardId.isNotEmpty) {
      body['reported_guard_id'] = reportedGuardId;
    }

    return _asObject(
      await _request(
        'POST',
        '/incidents',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> createSecurityIncident({
    required String reportType,
    required String title,
    required String description,
    String? location,
    String priority = 'MEDIUM',
  }) async {
    final body = <String, dynamic>{
      'report_type': reportType,
      'title': title.trim(),
      'description': description.trim(),
      'priority': priority,
    };

    if (location != null && location.trim().isNotEmpty) {
      body['location'] = location.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/incidents',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getMyIncidents() async {
    return _asObjectList(
      await _request(
        'GET',
        '/incidents/mine',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // GUARD EVIDENCE
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getMyEvidenceRequests() async {
    return _asObjectList(
      await _request(
        'GET',
        '/evidence-requests/mine',
        authenticated: true,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getIncidentEvidence(
    String incidentId,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObjectList(
      await _request(
        'GET',
        '/incidents/$id/evidence',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> submitIncidentEvidence({
    required String incidentId,
    required String evidenceType,
    required String fileName,
    required String fileUrl,
    String? requestId,
    String? description,
    String? fileHash,
    DateTime? collectedAt,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'evidence_type': evidenceType,
      'file_name': fileName.trim(),
      'file_url': fileUrl.trim(),
    };

    if (requestId != null && requestId.isNotEmpty) {
      body['request_id'] = requestId;
    }

    if (description != null && description.trim().isNotEmpty) {
      body['description'] = description.trim();
    }

    if (fileHash != null && fileHash.trim().isNotEmpty) {
      body['file_hash'] = fileHash.trim();
    }

    if (collectedAt != null) {
      body['collected_at'] = collectedAt.toUtc().toIso8601String();
    }

    return _asObject(
      await _request(
        'POST',
        '/incidents/$id/evidence',
        authenticated: true,
        body: body,
      ),
    );
  }

  // ---------------------------------------------------------
  // SUPERVISOR REGISTRATIONS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getPendingRegistrations() async {
    return _asObjectList(
      await _request(
        'GET',
        '/auth/supervisor/pending-registrations',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> approveRegistration(
    String userId,
  ) async {
    final id = Uri.encodeComponent(
      userId,
    );

    return _asObject(
      await _request(
        'POST',
        '/auth/supervisor/registrations/$id/approve',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> rejectRegistration(
    String userId, {
    required String rejectionReason,
  }) async {
    final id = Uri.encodeComponent(userId);
    final reason = rejectionReason.trim();

    if (reason.length < 3) {
      throw const ApiException('Enter a detailed rejection reason.');
    }

    return _asObject(
      await _request(
        'POST',
        '/auth/supervisor/registrations/$id/reject',
        authenticated: true,
        body: {
          'rejection_reason': reason,
        },
      ),
    );
  }
  // ---------------------------------------------------------
  // SUPERVISOR INCIDENTS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getSupervisorIncidents() async {
    return _asObjectList(
      await _request(
        'GET',
        '/supervisor/incidents',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> getSupervisorIncidentDetail(
    String incidentId,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObject(
      await _request(
        'GET',
        '/supervisor/incidents/$id',
        authenticated: true,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getSupervisorIncidentEvidence(
    String incidentId,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObjectList(
      await _request(
        'GET',
        '/supervisor/incidents/$id/evidence',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> uploadSupervisorIncidentEvidence({
    required String incidentId,
    required String fileName,
    required Uint8List bytes,
    required String evidenceType,
    String? description,
  }) async {
    if (bytes.isEmpty) {
      throw const ApiException(
        'The selected evidence file is empty.',
      );
    }

    final token = await getAccessToken();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Please log in to continue.',
        statusCode: 401,
      );
    }

    final uploadRequest = http.MultipartRequest(
      'POST',
      _uri('/messages/upload'),
    );

    uploadRequest.headers['Authorization'] = 'Bearer $token';
    uploadRequest.headers['Accept'] = 'application/json';

    uploadRequest.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: MediaType.parse(
          _guessMimeType(fileName),
        ),
      ),
    );

    late final http.StreamedResponse uploadResponse;

    try {
      uploadResponse = await uploadRequest.send().timeout(
            const Duration(seconds: 90),
          );
    } on TimeoutException {
      throw const ApiException(
        'The evidence upload took too long. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to upload the evidence. Check your internet connection.',
      );
    }

    final uploadBody = await uploadResponse.stream.bytesToString();

    dynamic uploadData;

    if (uploadBody.trim().isNotEmpty) {
      try {
        uploadData = jsonDecode(uploadBody);
      } on FormatException {
        uploadData = null;
      }
    }

    if (uploadResponse.statusCode < 200 || uploadResponse.statusCode >= 300) {
      throw ApiException(
        _errorMessage(
          uploadData,
          uploadResponse.statusCode,
        ),
        statusCode: uploadResponse.statusCode,
      );
    }

    final uploaded = _asObject(uploadData);

    final dynamic rawUrl =
        uploaded['file_url'] ?? uploaded['url'] ?? uploaded['attachment_url'];

    if (rawUrl is! String || rawUrl.trim().isEmpty) {
      throw const ApiException(
        'The server did not return the uploaded evidence URL.',
      );
    }

    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'evidence_type': evidenceType,
      'file_name': fileName.trim(),
      'file_url': rawUrl.trim(),
    };

    if (description != null && description.trim().isNotEmpty) {
      body['description'] = description.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/supervisor/incidents/$id/evidence',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> requestIncidentEvidence(
    String incidentId, {
    required String requestMessage,
    String? requestedFrom,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'request_message': requestMessage.trim(),
    };

    if (requestedFrom != null && requestedFrom.isNotEmpty) {
      body['requested_from'] = requestedFrom;
    }

    return _asObject(
      await _request(
        'POST',
        '/supervisor/incidents/$id/evidence-requests',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getIncidentEvidenceRequests(
    String incidentId,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObjectList(
      await _request(
        'GET',
        '/supervisor/incidents/$id/evidence-requests',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> reviewSupervisorIncident(
    String incidentId, {
    required String decision,
    String? notes,
    String? rejectionReason,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'decision': decision,
    };

    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }

    if (rejectionReason != null && rejectionReason.trim().isNotEmpty) {
      body['rejection_reason'] = rejectionReason.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/supervisor/incidents/$id/review',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> forwardIncident(
    String incidentId,
    String forensicOfficerId, {
    String? notes,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'forensic_officer_id': forensicOfficerId,
    };

    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/supervisor/incidents/$id/forward',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> submitSupervisorDecision(
    String incidentId, {
    required String decision,
    String? comment,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'decision': decision,
    };

    if (comment != null && comment.trim().isNotEmpty) {
      body['comment'] = comment.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/supervisor/incidents/$id/decision',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getForensicOfficers() async {
    return _asObjectList(
      await _request(
        'GET',
        '/supervisor/forensic-officers',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> updateGuardZone(
    String guardId,
    String zone,
  ) async {
    final id = Uri.encodeComponent(
      guardId,
    );

    return _asObject(
      await _request(
        'PATCH',
        '/supervisor/guards/$id/zone',
        authenticated: true,
        body: {
          'zone': zone,
        },
      ),
    );
  }

  Future<Map<String, dynamic>> updateProfile({
    required String fullName,
    required String email,
    required String phone,
  }) async {
    return _asObject(
      await _request(
        'PATCH',
        '/me/profile',
        authenticated: true,
        body: {
          'full_name': fullName.trim(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // SUPERVISOR GUARDS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getSupervisorGuards() async {
    return _asObjectList(
      await _request(
        'GET',
        '/supervisor/guards',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // FORENSIC INCIDENTS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getForensicIncidents() async {
    return _asObjectList(
      await _request(
        'GET',
        '/forensic/incidents',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> getForensicIncidentDetail(
    String incidentId,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObject(
      await _request(
        'GET',
        '/forensic/incidents/$id',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> addEvidenceExamination(
    String evidenceId, {
    required String examinationType,
    required String findings,
    String? toolUsed,
    String? resultHash,
    DateTime? startedAt,
    DateTime? completedAt,
  }) async {
    final id = Uri.encodeComponent(
      evidenceId,
    );

    final body = <String, dynamic>{
      'examination_type': examinationType,
      'findings': findings.trim(),
    };

    if (toolUsed != null && toolUsed.trim().isNotEmpty) {
      body['tool_used'] = toolUsed.trim();
    }

    if (resultHash != null && resultHash.trim().isNotEmpty) {
      body['result_hash'] = resultHash.trim();
    }

    if (startedAt != null) {
      body['started_at'] = startedAt.toUtc().toIso8601String();
    }

    if (completedAt != null) {
      body['completed_at'] = completedAt.toUtc().toIso8601String();
    }

    return _asObject(
      await _request(
        'POST',
        '/forensic/evidence/$id/examinations',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getForensicExaminations(
    String investigationId,
  ) async {
    final id = Uri.encodeComponent(
      investigationId,
    );

    return _asObjectList(
      await _request(
        'GET',
        '/forensic/investigations/$id/examinations',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> addIncidentTimeline(
    String incidentId, {
    required DateTime eventTime,
    required String title,
    String? description,
    String sourceType = 'OTHER',
    String? sourceReference,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'event_time': eventTime.toUtc().toIso8601String(),
      'title': title.trim(),
      'source_type': sourceType,
    };

    if (description != null && description.trim().isNotEmpty) {
      body['description'] = description.trim();
    }

    if (sourceReference != null && sourceReference.trim().isNotEmpty) {
      body['source_reference'] = sourceReference.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/forensic/incidents/$id/timeline',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> classifyIncident(
    String incidentId, {
    required String classification,
    String? notes,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'classification': classification,
    };

    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/forensic/incidents/$id/classification',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> saveForensicDraft(
    String incidentId, {
    String? classification,
    String? summary,
    String? notes,
    String? conclusion,
    String? recommendations,
    String? reportText,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{};

    if (classification != null && classification.isNotEmpty) {
      body['classification'] = classification;
    }

    if (summary != null && summary.trim().isNotEmpty) {
      body['summary'] = summary.trim();
    }

    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }

    if (conclusion != null && conclusion.trim().isNotEmpty) {
      body['conclusion'] = conclusion.trim();
    }

    if (recommendations != null && recommendations.trim().isNotEmpty) {
      body['recommendations'] = recommendations.trim();
    }

    if (reportText != null && reportText.trim().isNotEmpty) {
      body['report_text'] = reportText.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/forensic/incidents/$id/draft',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> getForensicDraft(
    String incidentId,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObject(
      await _request(
        'GET',
        '/forensic/incidents/$id/draft',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> submitForensicReport(
    String incidentId, {
    required String classification,
    required String summary,
    required String conclusion,
    required String reportText,
    String? notes,
    String? recommendations,
  }) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    final body = <String, dynamic>{
      'classification': classification,
      'summary': summary.trim(),
      'conclusion': conclusion.trim(),
      'report_text': reportText.trim(),
    };

    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }

    if (recommendations != null && recommendations.trim().isNotEmpty) {
      body['recommendations'] = recommendations.trim();
    }

    return _asObject(
      await _request(
        'POST',
        '/forensic/incidents/$id/submit',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> updateForensicInvestigation({
    required String incidentId,
    required String classification,
    required String summary,
    required String conclusion,
    required String reportText,
    String? notes,
    String? recommendations,
  }) async {
    return submitForensicReport(
      incidentId,
      classification: classification,
      summary: summary,
      conclusion: conclusion,
      reportText: reportText,
      notes: notes,
      recommendations: recommendations,
    );
  }

  // ---------------------------------------------------------
  // DIRECT MESSAGES
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> sendDirectMessage({
    required String recipientId,
    required String message,
    String? incidentId,
    String? attachmentUrl,
    String? attachmentName,
    String? attachmentType,
    int? attachmentSize,
  }) async {
    final body = <String, dynamic>{
      'recipient_id': recipientId,
      'message': message.trim(),
    };

    if (incidentId != null && incidentId.isNotEmpty) {
      body['incident_id'] = incidentId;
    }

    if (attachmentUrl != null && attachmentUrl.isNotEmpty) {
      body['attachment_url'] = attachmentUrl;
      body['attachment_name'] = attachmentName ?? 'attachment';
      body['attachment_type'] = attachmentType ?? 'application/octet-stream';

      if (attachmentSize != null) {
        body['attachment_size'] = attachmentSize;
      }
    }

    return _asObject(
      await _request(
        'POST',
        '/messages',
        authenticated: true,
        body: body,
      ),
    );
  }

  Future<Map<String, dynamic>> uploadMessageAttachment({
    required String filePath,
    String? contentType,
  }) async {
    final token = await getAccessToken();

    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Please log in to continue.',
        statusCode: 401,
      );
    }

    final request = http.MultipartRequest(
      'POST',
      _uri('/messages/upload'),
    );

    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';

    final mime = contentType ?? _guessMimeType(filePath);

    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        filePath,
        contentType: MediaType.parse(mime),
      ),
    );

    late final http.StreamedResponse response;

    try {
      response = await request.send().timeout(
            const Duration(seconds: 90),
          );
    } on TimeoutException {
      throw const ApiException(
        'The upload took too long. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Unable to upload the file. Check your internet connection.',
      );
    }

    final body = await response.stream.bytesToString();

    dynamic data;

    if (body.trim().isNotEmpty) {
      try {
        data = jsonDecode(body);
      } on FormatException {
        data = null;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _errorMessage(data, response.statusCode),
        statusCode: response.statusCode,
      );
    }

    return _asObject(data);
  }

  String _guessMimeType(String path) {
    final lower = path.toLowerCase();

    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return 'image/jpeg';
    }

    if (lower.endsWith('.png')) {
      return 'image/png';
    }

    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }

    if (lower.endsWith('.gif')) {
      return 'image/gif';
    }

    if (lower.endsWith('.pdf')) {
      return 'application/pdf';
    }

    if (lower.endsWith('.doc')) {
      return 'application/msword';
    }

    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.'
          'wordprocessingml.document';
    }

    if (lower.endsWith('.zip')) {
      return 'application/zip';
    }

    if (lower.endsWith('.txt')) {
      return 'text/plain';
    }

    return 'application/octet-stream';
  }

  Future<List<Map<String, dynamic>>> getDirectInbox() async {
    return _asObjectList(
      await _request(
        'GET',
        '/messages/inbox',
        authenticated: true,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getDirectSentMessages() async {
    return _asObjectList(
      await _request(
        'GET',
        '/messages/sent',
        authenticated: true,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getDirectConversation(
    String otherUserId,
  ) async {
    final id = Uri.encodeComponent(otherUserId);

    return _asObjectList(
      await _request(
        'GET',
        '/messages/conversation/$id',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> markDirectInboxRead() async {
    return _asObject(
      await _request(
        'POST',
        '/messages/inbox/read',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // ADMIN USERS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getAdminUsers() async {
    return _asObjectList(
      await _request(
        'GET',
        '/admin/users',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> suspendUser(
    String userId,
  ) async {
    final id = Uri.encodeComponent(
      userId,
    );

    return _asObject(
      await _request(
        'PATCH',
        '/admin/users/$id/suspend',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> activateUser(
    String userId,
  ) async {
    final id = Uri.encodeComponent(
      userId,
    );

    return _asObject(
      await _request(
        'PATCH',
        '/admin/users/$id/activate',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> changeUserRole(
    String userId,
    String role,
  ) async {
    final id = Uri.encodeComponent(
      userId,
    );

    return _asObject(
      await _request(
        'PATCH',
        '/admin/users/$id/role',
        authenticated: true,
        body: {
          'role': role,
        },
      ),
    );
  }

  Future<void> deleteUser(
    String userId,
  ) async {
    final id = Uri.encodeComponent(
      userId,
    );

    await _request(
      'DELETE',
      '/admin/users/$id',
      authenticated: true,
    );
  }

  // ---------------------------------------------------------
  // ADMIN INCIDENTS
  // ---------------------------------------------------------

  Future<List<Map<String, dynamic>>> getAdminIncidents() async {
    return _asObjectList(
      await _request(
        'GET',
        '/admin/incidents',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> reviewIncident(
    String incidentId,
    String decision,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObject(
      await _request(
        'POST',
        '/admin/incidents/$id/decision',
        authenticated: true,
        body: {
          'decision': decision,
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // ADMIN RECOVERY REQUESTS
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> requestIncidentRecovery(
    String incidentId,
    String reason,
  ) async {
    final id = Uri.encodeComponent(
      incidentId,
    );

    return _asObject(
      await _request(
        'POST',
        '/admin/incidents/$id/recovery-request',
        authenticated: true,
        body: {
          'reason': reason.trim(),
        },
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getAdminRecoveryRequests() async {
    return _asObjectList(
      await _request(
        'GET',
        '/admin/recovery-requests',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // PASSWORD RESET
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> forgotPassword(
    String email,
  ) async {
    return _asObject(
      await _request(
        'POST',
        '/auth/forgot-password',
        body: {
          'email': email.trim().toLowerCase(),
        },
      ),
    );
  }

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async {
    return _asObject(
      await _request(
        'POST',
        '/auth/reset-password',
        body: {
          'email': email.trim().toLowerCase(),
          'code': code.trim(),
          'new_password': newPassword,
          'confirm_password': confirmPassword,
        },
      ),
    );
  }

  Future<List<Map<String, dynamic>>> getMessageContacts() async {
    return _asObjectList(
      await _request(
        'GET',
        '/messages/contacts',
        authenticated: true,
      ),
    );
  }

  // ---------------------------------------------------------
  // ADMIN SUPERVISOR CREATION
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> createSupervisor({
    required String fullName,
    required String email,
    required String phone,
    required String zone,
    required String password,
    required String confirmPassword,
  }) async {
    return _asObject(
      await _request(
        'POST',
        '/admin/supervisors',
        authenticated: true,
        body: {
          'full_name': fullName.trim(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
          'zone': zone,
          'password': password,
          'confirm_password': confirmPassword,
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // ADMIN FORENSIC OFFICER CREATION
  // ---------------------------------------------------------

  Future<Map<String, dynamic>> createForensicOfficer({
    required String fullName,
    required String email,
    required String phone,
    required String zone,
    required String password,
    required String confirmPassword,
  }) async {
    return _asObject(
      await _request(
        'POST',
        '/admin/forensic-officers',
        authenticated: true,
        body: {
          'full_name': fullName.trim(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
          'zone': zone,
          'password': password,
          'confirm_password': confirmPassword,
        },
      ),
    );
  }

  Future<Map<String, dynamic>> getAuditLogs({
    String? action,
    String? actorId,
    String? entityType,
    String? entityId,
    DateTime? dateFrom,
    DateTime? dateTo,
    int page = 1,
    int pageSize = 50,
  }) async {
    if (page < 1) {
      throw const ApiException('Page must be at least 1.');
    }

    if (pageSize < 1 || pageSize > 200) {
      throw const ApiException(
        'Page size must be between 1 and 200.',
      );
    }

    final query = <String, String>{
      'page': page.toString(),
      'page_size': pageSize.toString(),
    };

    if (action != null && action.trim().isNotEmpty) {
      query['action'] = action.trim().toUpperCase();
    }

    if (actorId != null && actorId.trim().isNotEmpty) {
      query['actor_id'] = actorId.trim();
    }

    if (entityType != null && entityType.trim().isNotEmpty) {
      query['entity_type'] = entityType.trim().toUpperCase();
    }

    if (entityId != null && entityId.trim().isNotEmpty) {
      query['entity_id'] = entityId.trim();
    }

    if (dateFrom != null) {
      query['date_from'] = dateFrom.toUtc().toIso8601String();
    }

    if (dateTo != null) {
      query['date_to'] = dateTo.toUtc().toIso8601String();
    }

    final queryString = Uri(
      queryParameters: query,
    ).query;

    final data = _asObject(
      await _request(
        'GET',
        '/admin/audit-logs?$queryString',
        authenticated: true,
      ),
    );

    final rawItems = data['items'];

    if (rawItems is! List) {
      throw const ApiException(
        'The server returned an invalid audit log response.',
      );
    }

    return {
      ...data,
      'items': rawItems
          .map<Map<String, dynamic>>(
            (item) => _asObject(item),
          )
          .toList(),
      'total': data['total'] is int ? data['total'] : 0,
      'page': data['page'] is int ? data['page'] : page,
      'page_size': data['page_size'] is int ? data['page_size'] : pageSize,
    };
  }

  Future<List<Map<String, dynamic>>> getRejectedRegistrations() async {
    return _asObjectList(
      await _request(
        'GET',
        '/auth/supervisor/rejected-registrations',
        authenticated: true,
      ),
    );
  }

  Future<Map<String, dynamic>> checkRegistrationStatus({
    required String email,
    required String phone,
  }) async {
    return _asObject(
      await _request(
        'POST',
        '/auth/registration-status',
        body: {
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
        },
      ),
    );
  }
}
