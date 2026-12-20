import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class RegistrationStatusScreen extends StatefulWidget {
  const RegistrationStatusScreen({
    super.key,
    this.initialEmail,
    this.initialPhone,
  });

  final String? initialEmail;
  final String? initialPhone;

  @override
  State<RegistrationStatusScreen> createState() =>
      _RegistrationStatusScreenState();
}

class _RegistrationStatusScreenState extends State<RegistrationStatusScreen> {
  static const Color _background = Color(0xFF000000);
  static const Color _inputBackground = Color(0xFF191919);
  static const Color _red = Color(0xFFEF0033);
  static const Color _mutedText = Color(0xFFBDBDBD);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();

    _emailController.text = widget.initialEmail ?? '';
    _phoneController.text = widget.initialPhone ?? '';

    final hasEmail = (widget.initialEmail ?? '').isNotEmpty;
    final hasPhone = (widget.initialPhone ?? '').isNotEmpty;

    if (hasEmail && hasPhone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkStatus();
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    if (_isLoading) {
      return;
    }

    final form = _formKey.currentState;

    if (form == null || !form.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _result = null;
    });

    try {
      final data = await ApiService.instance.checkRegistrationStatus(
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _result = data;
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
            : 'Could not check your registration status.';
      });
    }
  }

  InputDecoration _decoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: _mutedText,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: _inputBackground,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 22,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: _red,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: Color(0xFFFF7B94),
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(
          color: Color(0xFFFF7B94),
          width: 1.4,
        ),
      ),
      errorStyle: const TextStyle(
        color: Color(0xFFFF9AAF),
        fontSize: 12,
      ),
    );
  }

  Widget _buildHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'SecureChat',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: ' Forensics',
                style: TextStyle(color: _red),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 33,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.1,
            height: 1.2,
          ),
        ),
        SizedBox(height: 30),
        Text(
          'Check your\nregistration status.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w400,
            height: 1.5,
          ),
        ),
        SizedBox(height: 14),
        Text(
          'Enter the email and phone number you used to register.',
          style: TextStyle(
            color: _mutedText,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString().toUpperCase();
    final name = (data['full_name'] ?? 'Guard').toString();

    if (status == 'PENDING_APPROVAL') {
      return _StatusPanel(
        icon: Icons.hourglass_top_rounded,
        color: const Color(0xFFEF6C00),
        title: 'Awaiting approval',
        message:
            'Hello $name. Your registration was received and is waiting for '
            'a Supervisor to review it. Check again later.',
        actionLabel: 'Check again',
        onAction: _checkStatus,
      );
    }

    if (status == 'ACTIVE' && data['active'] == true) {
      return _StatusPanel(
        icon: Icons.verified_rounded,
        color: const Color(0xFF16A34A),
        title: 'Approved',
        message: 'Hello $name. Your Guard account has been approved. '
            'You can now log in with your email or phone and password.',
        actionLabel: 'Go to login',
        onAction: () {
          Navigator.of(context).pop(true);
        },
      );
    }

    if (status == 'REJECTED') {
      final reason = (data['rejection_reason'] ?? '').toString().trim();

      return _StatusPanel(
        icon: Icons.cancel_rounded,
        color: const Color(0xFFDC2626),
        title: 'Registration rejected',
        message: 'Hello $name. Your Guard registration was not approved by the '
            'Supervisor.',
        reason: reason.isEmpty ? 'No reason was provided.' : reason,
        actionLabel: 'Check another registration',
        onAction: () {
          setState(() {
            _result = null;
            _errorMessage = null;
          });
        },
      );
    }

    return _StatusPanel(
      icon: Icons.info_outline_rounded,
      color: _red,
      title: 'Status unavailable',
      message: 'Your registration status is "$status". Contact support if you '
          'need help accessing your account.',
      actionLabel: 'Check again',
      onAction: _checkStatus,
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _emailController,
            enabled: !_isLoading,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            cursorColor: _red,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            decoration: _decoration(hint: 'Email address'),
            validator: (value) {
              final email = value?.trim() ?? '';

              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                return 'Enter a valid email address.';
              }

              return null;
            },
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _phoneController,
            enabled: !_isLoading,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            cursorColor: _red,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            decoration: _decoration(hint: 'Phone number, e.g. 0712345678'),
            onFieldSubmitted: (_) => _checkStatus(),
            validator: (value) {
              if (!RegExp(r'^[0-9]{10}$').hasMatch(value ?? '')) {
                return 'Enter exactly 10 digits.';
              }

              return null;
            },
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2B1018),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF652032)),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(
                  color: Color(0xFFFFA5B7),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ],
          const SizedBox(height: 28),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: _isLoading ? null : _checkStatus,
              style: FilledButton.styleFrom(
                backgroundColor: _red,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF86152D),
                disabledForegroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: _isLoading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Checking status…',
                          style: TextStyle(fontSize: 17),
                        ),
                      ],
                    )
                  : const Text(
                      'Check status',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 18),
          TextButton(
            onPressed: _isLoading
                ? null
                : () {
                    Navigator.of(context).pop(false);
                  },
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text(
              'Back to login',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 48,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 32),
                  if (_result != null) ...[
                    _buildStatusCard(_result!),
                    const SizedBox(height: 18),
                  ],
                  _buildForm(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.reason,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final String? reason;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF191919),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              height: 1.55,
            ),
          ),
          if (reason != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withValues(alpha: 0.18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Supervisor reason',
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    reason!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color.withValues(alpha: 0.6)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 15,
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
