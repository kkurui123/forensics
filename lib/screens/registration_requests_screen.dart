import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

enum _RegistrationFilter { pending, approved, rejected }

class RegistrationRequestsScreen extends StatefulWidget {
  const RegistrationRequestsScreen({super.key});

  @override
  State<RegistrationRequestsScreen> createState() =>
      _RegistrationRequestsScreenState();
}

class _RegistrationRequestsScreenState
    extends State<RegistrationRequestsScreen> {
  final List<Map<String, dynamic>> _pending = [];
  final List<Map<String, dynamic>> _activeGuards = [];
  final List<Map<String, dynamic>> _rejected = [];

  _RegistrationFilter _filter = _RegistrationFilter.pending;
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _errorMessage;

  List<Map<String, dynamic>> get _visible {
    switch (_filter) {
      case _RegistrationFilter.pending:
        return _pending;
      case _RegistrationFilter.approved:
        return _activeGuards;
      case _RegistrationFilter.rejected:
        return _rejected;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final requests = await ApiService.instance.getPendingRegistrations();
      final guards = await ApiService.instance.getSupervisorGuards();
      final rejected = await ApiService.instance.getRejectedRegistrations();

      if (!mounted) {
        return;
      }

      setState(() {
        _pending
          ..clear()
          ..addAll(requests);

        _activeGuards
          ..clear()
          ..addAll(guards);

        _rejected
          ..clear()
          ..addAll(rejected);

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = error is ApiException
            ? error.message
            : 'Could not load registration requests.';
      });
    }
  }

  Future<void> _approve(Map<String, dynamic> user) async {
    if (_isProcessing) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve guard?'),
        content: Text(
          '${user['full_name'] ?? 'This guard'} will be approved and added '
          'to the active guard list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await ApiService.instance.approveRegistration(user['id'].toString());

      if (!mounted) {
        return;
      }

      await _loadRequests();

      if (!mounted) {
        return;
      }

      setState(() => _filter = _RegistrationFilter.approved);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guard approved successfully.')),
      );
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _reject(Map<String, dynamic> user) async {
    if (_isProcessing) {
      return;
    }

    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject registration?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Provide a clear reason for rejecting this registration.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Rejection reason',
                hintText: 'e.g. Incomplete identification details',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () {
              if (reasonController.text.trim().length < 5) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Enter a detailed rejection reason.'),
                  ),
                );
                return;
              }
              Navigator.pop(context, true);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      reasonController.dispose();
      return;
    }

    final reason = reasonController.text.trim();
    reasonController.dispose();

    setState(() => _isProcessing = true);

    try {
      await ApiService.instance.rejectRegistration(
        user['id'].toString(),
        rejectionReason: reason,
      );

      if (!mounted) {
        return;
      }

      await _loadRequests();

      if (!mounted) {
        return;
      }

      setState(() => _filter = _RegistrationFilter.rejected);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guard registration rejected.')),
      );
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _suspendGuard(Map<String, dynamic> guard) async {
    if (_isProcessing) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Suspend guard?'),
        content: Text(
          '${guard['full_name'] ?? 'This guard'} will no longer be able '
          'to log in until reactivated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEA580C),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Suspend'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await ApiService.instance.suspendUser(guard['id'].toString());

      if (!mounted) {
        return;
      }

      setState(() {
        final index = _activeGuards.indexWhere(
          (item) => item['id'] == guard['id'],
        );

        if (index != -1) {
          _activeGuards[index] = {
            ..._activeGuards[index],
            'is_suspended': true,
            'status': 'SUSPENDED',
          };
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guard suspended successfully.')),
      );
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _activateGuard(Map<String, dynamic> guard) async {
    if (_isProcessing) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Activate guard?'),
        content: Text(
          '${guard['full_name'] ?? 'This guard'} will be able to log in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Activate'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await ApiService.instance.activateUser(guard['id'].toString());

      if (!mounted) {
        return;
      }

      setState(() {
        final index = _activeGuards.indexWhere(
          (item) => item['id'] == guard['id'],
        );

        if (index != -1) {
          _activeGuards[index] = {
            ..._activeGuards[index],
            'is_suspended': false,
            'status': 'ACTIVE',
          };
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guard activated successfully.')),
      );
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _deleteGuard(Map<String, dynamic> guard) async {
    if (_isProcessing) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete guard?'),
        content: Text(
          '${guard['full_name'] ?? 'This guard'} will be removed from the '
          'system. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await ApiService.instance.deleteUser(guard['id'].toString());

      if (!mounted) {
        return;
      }

      setState(() {
        _activeGuards.removeWhere((item) => item['id'] == guard['id']);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guard deleted successfully.')),
      );
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showError(Object error) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is ApiException
              ? error.message
              : 'Action failed. Please try again.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _visible;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F9FE),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF0D47A1),
        title: const Text(
          'Registration Requests',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadRequests,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRequests,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _Header(
              pending: _pending.length,
              approved: _activeGuards.length,
              rejected: _rejected.length,
            ),
            const SizedBox(height: 16),
            _FilterBar(
              selected: _filter,
              pendingCount: _pending.length,
              approvedCount: _activeGuards.length,
              rejectedCount: _rejected.length,
              onChanged: (filter) {
                setState(() => _filter = filter);
              },
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              _ErrorState(
                message: _errorMessage!,
                onRetry: _loadRequests,
              )
            else if (items.isEmpty)
              _EmptyState(filter: _filter)
            else
              ...items.map(
                (user) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RegistrationCard(
                    user: user,
                    filter: _filter,
                    processing: _isProcessing,
                    onApprove: () => _approve(user),
                    onReject: () => _reject(user),
                    onSuspend: () => _suspendGuard(user),
                    onActivate: () => _activateGuard(user),
                    onDelete: () => _deleteGuard(user),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.pending,
    required this.approved,
    required this.rejected,
  });

  final int pending;
  final int approved;
  final int rejected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0D47A1),
            Color(0xFF1E88E5),
            Color(0xFF42A5F5),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.how_to_reg_rounded,
                  color: Colors.white,
                  size: 27,
                ),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Guard registrations',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Approve new guards and manage active accounts.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _Count(value: pending, label: 'Pending')),
              const SizedBox(width: 8),
              Expanded(child: _Count(value: approved, label: 'Guards')),
              const SizedBox(width: 8),
              Expanded(child: _Count(value: rejected, label: 'Rejected')),
            ],
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selected,
    required this.pendingCount,
    required this.approvedCount,
    required this.rejectedCount,
    required this.onChanged,
  });

  final _RegistrationFilter selected;
  final int pendingCount;
  final int approvedCount;
  final int rejectedCount;
  final ValueChanged<_RegistrationFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Tab(
              label: 'Pending',
              count: pendingCount,
              selected: selected == _RegistrationFilter.pending,
              color: const Color(0xFFEF6C00),
              onTap: () => onChanged(_RegistrationFilter.pending),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _Tab(
              label: 'Guards',
              count: approvedCount,
              selected: selected == _RegistrationFilter.approved,
              color: const Color(0xFF16A34A),
              onTap: () => onChanged(_RegistrationFilter.approved),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _Tab(
              label: 'Rejected',
              count: rejectedCount,
              selected: selected == _RegistrationFilter.rejected,
              color: const Color(0xFFDC2626),
              onTap: () => onChanged(_RegistrationFilter.rejected),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.count,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? color : colors.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? color.withValues(alpha: 0.1)
                      : colors.onSurfaceVariant.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? color : colors.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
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

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.user,
    required this.filter,
    required this.processing,
    required this.onApprove,
    required this.onReject,
    required this.onSuspend,
    required this.onActivate,
    required this.onDelete,
  });

  final Map<String, dynamic> user;
  final _RegistrationFilter filter;
  final bool processing;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onSuspend;
  final VoidCallback onActivate;
  final VoidCallback onDelete;

  Color get _accent {
    switch (filter) {
      case _RegistrationFilter.pending:
        return const Color(0xFFEF6C00);
      case _RegistrationFilter.approved:
        return const Color(0xFF16A34A);
      case _RegistrationFilter.rejected:
        return const Color(0xFFDC2626);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reason = (user['rejection_reason'] ?? '').toString();

    final isSuspended = filter == _RegistrationFilter.approved &&
        ((user['is_suspended'] == true) ||
            (user['status']?.toString().toUpperCase() == 'SUSPENDED'));

    final accent = isSuspended ? const Color(0xFFEA580C) : _accent;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  filter == _RegistrationFilter.pending
                      ? Icons.person_add_alt_1_rounded
                      : filter == _RegistrationFilter.approved
                          ? isSuspended
                              ? Icons.pause_circle_outline_rounded
                              : Icons.verified_user_rounded
                          : Icons.person_off_rounded,
                  color: accent,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (user['full_name'] ?? 'Guard').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (user['email'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  filter == _RegistrationFilter.approved
                      ? (isSuspended ? 'SUSPENDED' : 'ACTIVE')
                      : filter.name.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                icon: Icons.phone_outlined,
                text: (user['phone'] ?? 'No phone').toString(),
              ),
              _Chip(
                icon: Icons.location_on_outlined,
                text: (user['zone'] ?? 'Not assigned').toString(),
              ),
            ],
          ),
          if (filter == _RegistrationFilter.pending) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: processing ? null : onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: processing ? null : onApprove,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ] else if (filter == _RegistrationFilter.approved) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: processing
                        ? null
                        : isSuspended
                            ? onActivate
                            : onSuspend,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isSuspended
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFEA580C),
                    ),
                    icon: Icon(
                      isSuspended
                          ? Icons.play_circle_outline_rounded
                          : Icons.pause_circle_outline_rounded,
                    ),
                    label: Text(isSuspended ? 'Activate' : 'Suspend'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: processing ? null : onDelete,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.055),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: accent.withValues(alpha: 0.13),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rejection reason',
                    style: TextStyle(
                      color: accent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    reason.isEmpty ? 'No reason recorded.' : reason,
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colors.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter});

  final _RegistrationFilter filter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final text = switch (filter) {
      _RegistrationFilter.pending => 'No pending requests',
      _RegistrationFilter.approved => 'No guards yet',
      _RegistrationFilter.rejected => 'No rejected requests yet',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      child: Column(
        children: [
          Icon(
            filter == _RegistrationFilter.pending
                ? Icons.pending_actions_rounded
                : filter == _RegistrationFilter.approved
                    ? Icons.verified_user_rounded
                    : Icons.person_off_rounded,
            size: 46,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            text,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            filter == _RegistrationFilter.pending
                ? 'New guard registrations will appear here.'
                : filter == _RegistrationFilter.approved
                    ? 'Approved guards will appear here.'
                    : 'Rejected guards and their reasons will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, size: 46, color: colors.error),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
