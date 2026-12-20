import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class AdminChangeGuardRoleScreen extends StatefulWidget {
  const AdminChangeGuardRoleScreen({super.key});

  @override
  State<AdminChangeGuardRoleScreen> createState() =>
      _AdminChangeGuardRoleScreenState();
}

class _AdminChangeGuardRoleScreenState
    extends State<AdminChangeGuardRoleScreen> {
  List<Map<String, dynamic>> _guards = [];

  bool _isLoading = true;
  bool _isUpdating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadGuards();
  }

  Future<void> _loadGuards() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final guards = await ApiService.instance.getAdminUsers();

      if (!mounted) {
        return;
      }

      final guardAccounts = guards
          .where(
            (user) => (user['role'] ?? '').toString().toUpperCase() == 'GUARD',
          )
          .toList();

      setState(() {
        _guards = guardAccounts;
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

  Future<void> _makeSupervisor(String userId, String fullName) async {
    if (_isUpdating) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Make Supervisor'),
          content: Text(
            'Change $fullName from Guard to Supervisor?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Yes, change role'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isUpdating = true;
      _errorMessage = null;
    });

    try {
      await ApiService.instance.changeUserRole(
        userId,
        'SUPERVISOR',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$fullName is now a Supervisor.'),
        ),
      );

      await _loadGuards();
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not change the guard role.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Make Guard a Supervisor'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadGuards,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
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
                  )
                : _guards.isEmpty
                    ? const Center(
                        child: Text('No guard accounts found.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _guards.length,
                        itemBuilder: (context, index) {
                          final guard = _guards[index];
                          final userId = (guard['id'] ?? '').toString();
                          final fullName =
                              (guard['full_name'] ?? 'Guard').toString();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              title: Text(
                                fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${guard['email'] ?? ''}\n'
                                'Zone: ${guard['zone'] ?? 'Not assigned'}',
                              ),
                              isThreeLine: true,
                              trailing: FilledButton(
                                onPressed: _isUpdating
                                    ? null
                                    : () => _makeSupervisor(
                                          userId,
                                          fullName,
                                        ),
                                child: const Text('Make Supervisor'),
                              ),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
