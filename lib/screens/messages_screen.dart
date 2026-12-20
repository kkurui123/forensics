import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'direct_message_screen.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _contacts = [];
  List<Map<String, dynamic>> _filteredContacts = [];

  String _currentRole = '';
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;

  bool get _isForensicOfficer {
    return _currentRole.contains('FORENSIC');
  }

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ensureCurrentRole() async {
    if (_currentRole.isNotEmpty) {
      return;
    }

    try {
      final user = await ApiService.instance.getCurrentUser();
      _currentRole = (user['role'] ?? '').toString().toUpperCase();
    } catch (_) {
      _currentRole = '';
    }
  }

  Future<void> _loadContacts({bool showSpinner = true}) async {
    if (_isRefreshing) {
      return;
    }

    if (showSpinner && _contacts.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    _isRefreshing = true;

    try {
      await _ensureCurrentRole();

      final contacts = await ApiService.instance.getMessageContacts();

      if (!mounted) {
        return;
      }

      final visibleContacts = _isForensicOfficer
          ? contacts.where(_isSupervisor).toList()
          : contacts;

      setState(() {
        _contacts = visibleContacts;
        _isLoading = false;
        _isRefreshing = false;
      });

      _filterContacts(_searchController.text);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _isRefreshing = false;

        if (_contacts.isEmpty) {
          _errorMessage = error is ApiException
              ? error.message
              : 'Could not load contacts.';
        }
      });
    }
  }

  String _roleOf(Map<String, dynamic> contact) {
    return (contact['role'] ?? '').toString().toUpperCase();
  }

  String _nameOf(Map<String, dynamic> contact) {
    return (contact['full_name'] ?? contact['name'] ?? 'User').toString();
  }

  String _roleLabel(Map<String, dynamic> contact) {
    final role = _roleOf(contact);

    if (role.contains('FORENSIC')) {
      return 'Forensic Officer';
    }

    if (role.contains('SUPERVISOR')) {
      return 'Supervisor';
    }

    if (role.contains('ADMIN')) {
      return 'Admin';
    }

    if (role.contains('GUARD')) {
      return 'Guard';
    }

    return 'User';
  }

  bool _isGuard(Map<String, dynamic> contact) {
    return _roleOf(contact).contains('GUARD');
  }

  bool _isSupervisor(Map<String, dynamic> contact) {
    return _roleOf(contact).contains('SUPERVISOR');
  }

  int _unreadOf(Map<String, dynamic> contact) {
    final value = contact['unread_count'];

    if (value is int) {
      return value;
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  void _filterContacts(String value) {
    final query = value.trim().toLowerCase();

    setState(() {
      if (query.isEmpty) {
        _filteredContacts = List<Map<String, dynamic>>.from(_contacts);
        return;
      }

      _filteredContacts = _contacts.where((contact) {
        final name = _nameOf(contact).toLowerCase();
        final email = (contact['email'] ?? '').toString().toLowerCase();
        final zone = (contact['zone'] ?? '').toString().toLowerCase();
        final role = _roleLabel(contact).toLowerCase();

        return name.contains(query) ||
            email.contains(query) ||
            zone.contains(query) ||
            role.contains(query);
      }).toList();
    });
  }

  Future<void> _openConversation(Map<String, dynamic> contact) async {
    final userId = (contact['id'] ?? '').toString();

    if (userId.isEmpty) {
      return;
    }

    if (_isForensicOfficer && !_isSupervisor(contact)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Forensic Officers can only message a Supervisor.',
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DirectMessageScreen(
          userId: userId,
          name: _nameOf(contact),
          role: _roleLabel(contact),
        ),
      ),
    );

    await _loadContacts(showSpinner: false);
  }

  Widget _buildAvatar(Map<String, dynamic> contact) {
    final name = _nameOf(contact);
    final initial = name.isEmpty ? 'U' : name[0].toUpperCase();
    final photo = (contact['profile_photo_url'] ?? '').toString();
    final isGuard = _isGuard(contact);
    final isSupervisor = _isSupervisor(contact);

    final color = isGuard
        ? const Color(0xFF1E88E5)
        : isSupervisor
            ? const Color(0xFF7B1FA2)
            : const Color(0xFF546E7A);

    if (photo.isEmpty) {
      return CircleAvatar(
        radius: 24,
        backgroundColor: color.withValues(alpha: 0.12),
        child: Text(
          initial,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      );
    }

    final url =
        photo.startsWith('http') ? photo : '${ApiService.baseUrl}$photo';

    return CircleAvatar(
      radius: 24,
      backgroundImage: NetworkImage(url),
      backgroundColor: color.withValues(alpha: 0.12),
    );
  }

  Widget _buildContact(Map<String, dynamic> contact) {
    final name = _nameOf(contact);
    final zone = (contact['zone'] ?? '').toString();
    final email = (contact['email'] ?? '').toString();
    final role = _roleLabel(contact);
    final unread = _unreadOf(contact);

    final subtitleParts = <String>[
      role,
      if (zone.isNotEmpty) zone,
      if (email.isNotEmpty) email,
    ];

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE3EDF5)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 6,
        ),
        leading: _buildAvatar(contact),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF263238),
                ),
              ),
            ),
            if (unread > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E88E5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            subtitleParts.join(' • '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF78909C),
            ),
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: Color(0xFF90A4AE),
        ),
        onTap: () => _openConversation(contact),
      ),
    );
  }

  List<Widget> _buildSections() {
    if (_isForensicOfficer) {
      final supervisors = _filteredContacts.where(_isSupervisor).toList();

      if (supervisors.isEmpty) {
        return [];
      }

      return [
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            'Your Supervisor',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF37474F),
            ),
          ),
        ),
        ...supervisors.map(_buildContact),
      ];
    }

    final guards = _filteredContacts.where(_isGuard).toList();
    final others = _filteredContacts.where((c) => !_isGuard(c)).toList();
    final children = <Widget>[];

    if (guards.isNotEmpty) {
      children.add(
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            'Guards',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF37474F),
            ),
          ),
        ),
      );
      children.addAll(guards.map(_buildContact));
    }

    if (others.isNotEmpty) {
      children.add(
        const Padding(
          padding: EdgeInsets.only(top: 14, bottom: 8),
          child: Text(
            'Other contacts',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF37474F),
            ),
          ),
        ),
      );
      children.addAll(others.map(_buildContact));
    }

    return children;
  }

  @override
  Widget build(BuildContext context) {
    final guardCount = _contacts.where(_isGuard).length;
    final supervisorCount = _contacts.where(_isSupervisor).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F9FE),
      appBar: AppBar(
        title: const Text('Messages'),
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed:
                _isRefreshing ? null : () => _loadContacts(showSpinner: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _filterContacts,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: _isForensicOfficer
                    ? 'Search your Supervisor'
                    : 'Search guards by name, zone, or email',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          _filterContacts('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE3EDF5)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE3EDF5)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFF1E88E5),
                    width: 1.3,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Icon(
                  _isForensicOfficer
                      ? Icons.support_agent_rounded
                      : Icons.shield_rounded,
                  size: 16,
                  color: const Color(0xFF1E88E5),
                ),
                const SizedBox(width: 6),
                Text(
                  _isForensicOfficer
                      ? '$supervisorCount Supervisor available'
                      : '$guardCount Guards available',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF546E7A),
                  ),
                ),
              ],
            ),
          ),
          if (_isForensicOfficer) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: Color(0xFF7B1FA2),
                  ),
                  SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Forensic Officers can only message a Supervisor.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7B1FA2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _contacts.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF1E88E5)),
      );
    }

    if (_errorMessage != null && _contacts.isEmpty) {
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
                onPressed: _loadContacts,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredContacts.isEmpty) {
      final hasSearch = _searchController.text.trim().isNotEmpty;

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isForensicOfficer
                    ? Icons.support_agent_outlined
                    : Icons.people_outline_rounded,
                size: 44,
                color: const Color(0xFF90A4AE),
              ),
              const SizedBox(height: 12),
              Text(
                hasSearch
                    ? 'No contacts match your search.'
                    : _isForensicOfficer
                        ? 'No Supervisor contact is available yet.'
                        : 'No contacts available yet.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF546E7A)),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF1E88E5),
      onRefresh: () => _loadContacts(showSpinner: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: _buildSections(),
      ),
    );
  }
}
