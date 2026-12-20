import 'package:material_ui/material_ui.dart';

class GuardHelpScreen extends StatelessWidget {
  const GuardHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _HelpCard(
            title: 'Report an Incident',
            children: [
              const Text(
                'Use Incident Reports to report a security concern, '
                'suspicious activity, emergency, or other incident.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose the correct report type, write a clear reason, '
                'and submit the report. Your Supervisor will review it.',
              ),
            ],
          ),
          _HelpCard(
            title: 'Encrypted Chat',
            children: [
              const Text(
                'SecureChat uses end-to-end encryption for messages.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Your messages are encrypted on your device before they '
                'are sent. Only you and the person you are chatting with '
                'can read them.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Do not share your password, verification codes, or '
                'device with anyone.',
              ),
            ],
          ),
          _HelpCard(
            title: 'Supervisor Approval',
            children: [
              const Text(
                'After registering, your account may need approval from '
                'a Supervisor before you can access Guard features.',
              ),
              const SizedBox(height: 8),
              const Text(
                'If your account is still pending, contact your Supervisor '
                'or wait until it is approved.',
              ),
            ],
          ),
          _HelpCard(
            title: 'Forgot Password',
            children: [
              const Text(
                'If you forget your password, use Forgot Password on the '
                'login screen.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter the email linked to your account, follow the '
                'instructions sent to you, and create a new password.',
              ),
            ],
          ),
          _HelpCard(
            title: 'Account Problems',
            children: [
              const Text(
                'If you cannot log in, your account may be suspended, '
                'pending approval, or your password may be incorrect.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Contact your Supervisor or Administrator for help.',
              ),
            ],
          ),
          _HelpCard(
            title: 'Safety Tips',
            children: [
              const Text(
                '• Report incidents immediately.\n'
                '• Do not share confidential information in public.\n'
                '• Keep your app and device updated.\n'
                '• Log out if you use a shared device.\n'
                '• Contact your Supervisor for urgent security issues.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}
