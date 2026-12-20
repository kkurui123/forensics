import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../widgets/profile_avatar.dart';

class GuardManagementScreen extends StatefulWidget {
  const GuardManagementScreen({super.key});

  @override
  State<GuardManagementScreen> createState() => _GuardManagementScreenState();
}

class _GuardManagementScreenState extends State<GuardManagementScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _guards = [];
  List<Map<String, dynamic>> _filteredGuards = [];

  bool _isLoading = true;
  String? _errorMessage;

  String? _busyGuardId;

  final List<String> _zones = [
    'Gate A',
    'Gate B',
    'Gate C',
    'Gate D',
    'Gate E',
  ];

  @override
  void initState() {
    super.initState();
    _loadGuards();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadGuards() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final guards = await ApiService.instance.getSupervisorGuards();

      if (!mounted) {
        return;
      }

      setState(() {
        _guards = guards;
        _filteredGuards = List<Map<String, dynamic>>.from(guards);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not load guards. Please try again.';

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });
    }
  }

  void _filterGuards(String value) {
    final query = value.trim().toLowerCase();

    setState(() {
      if (query.isEmpty) {
        _filteredGuards = List<Map<String, dynamic>>.from(_guards);
      } else {
        _filteredGuards = _guards.where((guard) {
          final name = (guard['full_name'] ?? '').toString().toLowerCase();
          final email = (guard['email'] ?? '').toString().toLowerCase();
          final phone = (guard['phone'] ?? '').toString().toLowerCase();
          final zone = (guard['zone'] ?? '').toString().toLowerCase();

          return name.contains(query) ||
              email.contains(query) ||
              phone.contains(query) ||
              zone.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _changeZone(Map<String, dynamic> guard) async {
    final guardId = (guard['id'] ?? '').toString();
    final currentZone = (guard['zone'] ?? '').toString();

    final selectedZone = await showDialog<String>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text('Change Zone'),
          children: _zones.map((zone) {
            return SimpleDialogOption(
              onPressed: () => Navigator.pop(context, zone),
              child: Text(zone),
            );
          }).toList(),
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (selectedZone == null || selectedZone == currentZone) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Change zone'),
          content: Text(
            'Change this guard’s zone from '
            '${currentZone.isEmpty ? 'No zone' : currentZone} '
            'to $selectedZone?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Change zone'),
            ),
          ],
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (confirmed != true) {
      return;
    }

    setState(() {
      _busyGuardId = guardId;
    });

    try {
      final updated = await ApiService.instance.updateGuardZone(
        guardId,
        selectedZone,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        final index = _guards.indexWhere(
          (item) => (item['id'] ?? '').toString() == guardId,
        );

        if (index != -1) {
          _guards[index] = updated;
        }

        _filterGuards(_searchController.text);
        _busyGuardId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Zone changed to $selectedZone. '
            'The guard has been notified.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not change the guard zone.';

      setState(() {
        _busyGuardId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEFF6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E88E5),
        foregroundColor: Colors.white,
        title: const Text('Guard Management'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _filterGuards,
              decoration: InputDecoration(
                hintText: 'Search by name, zone, email, or phone',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF1E88E5),
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Color(0xFF78909C),
                        ),
                        onPressed: () {
                          _searchController.clear();
                          _filterGuards('');
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.shield_rounded,
                  size: 18,
                  color: Color(0xFF1E88E5),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_filteredGuards.length} guards',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF546E7A),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Refresh guards',
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 20,
                    color: Color(0xFF1E88E5),
                  ),
                  onPressed: _isLoading ? null : _loadGuards,
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF1E88E5),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEBEE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  size: 36,
                  color: Color(0xFFEF5350),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF37474F),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadGuards,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredGuards.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 48,
                color: Color(0xFF1E88E5),
              ),
              SizedBox(height: 16),
              Text(
                'No guards found',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF263238),
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Try another name, zone, email, or phone number.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF78909C),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF1E88E5),
      onRefresh: _loadGuards,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: _filteredGuards.length,
        itemBuilder: (context, index) {
          final guard = _filteredGuards[index];

          return _GuardCard(
            guard: guard,
            isBusy: _busyGuardId == (guard['id'] ?? '').toString(),
            onChangeZone: () => _changeZone(guard),
          );
        },
      ),
    );
  }
}

class _GuardCard extends StatelessWidget {
  const _GuardCard({
    required this.guard,
    required this.isBusy,
    required this.onChangeZone,
  });

  final Map<String, dynamic> guard;
  final bool isBusy;
  final VoidCallback onChangeZone;

  String get _name =>
      (guard['full_name'] ?? guard['name'] ?? 'Guard').toString();

  String get _email => (guard['email'] ?? '').toString();

  String get _phone =>
      (guard['phone'] ?? guard['phone_number'] ?? '').toString();

  String get _zone => (guard['zone'] ?? '').toString();

  String get _photoUrl => (guard['profile_photo_url'] ?? '').toString();

  bool get _isSuspended => guard['is_suspended'] == true;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              ProfileAvatar(
                name: _name,
                photoUrl: _photoUrl,
                radius: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF263238),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF78909C),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _phone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF78909C),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _isSuspended
                      ? const Color(0xFFFFEBEE)
                      : const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _isSuspended ? 'SUSPENDED' : 'ACTIVE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _isSuspended
                        ? const Color(0xFFC62828)
                        : const Color(0xFF2E7D32),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 14,
                color: Color(0xFF78909C),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _zone.isEmpty ? 'No zone assigned' : _zone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF78909C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isBusy)
            const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Color(0xFF1E88E5),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onChangeZone,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1E88E5),
                  side: BorderSide(
                    color: const Color(0xFF1E88E5).withValues(alpha: 0.4),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(
                  Icons.location_on_rounded,
                  size: 18,
                ),
                label: const Text(
                  'Change Zone',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
