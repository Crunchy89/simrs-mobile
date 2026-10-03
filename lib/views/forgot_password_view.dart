import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/form_card_page.dart';

class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key, required this.authApi});

  final AuthApi authApi;

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _saving = false;
  bool _sent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _requestLink() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _saving) {
      return;
    }
    setState(() => _saving = true);
    final result = await widget.authApi.requestPasswordReset(
      email: _emailController.text.trim(),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      _sent = result.success;
    });
    if (!result.success) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormCardPage(
      child: _sent
          ? _SentNotice(onDone: () => Navigator.of(context).pop())
          : _form(theme),
    );
  }

  Widget _form(ThemeData theme) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Mark(icon: Icons.mail_outline_rounded),
          const SizedBox(height: 18),
          Text(
            'Forgot password',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter the email you use to sign in. We will send a reset link there. It is not shown in the app.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            key: const Key('forgot-email-field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
            validator: (value) {
              final email = value?.trim() ?? '';
              final looksLikeEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                  .hasMatch(email);
              if (!looksLikeEmail || email.length < 6 || email.length > 50) {
                return 'Enter a valid email';
              }
              return null;
            },
            onFieldSubmitted: (_) => _requestLink(),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('forgot-submit-button'),
            onPressed: _saving ? null : _requestLink,
            child: Text(_saving ? 'Sending…' : 'Send reset email'),
          ),
        ],
      ),
    );
  }
}

class _SentNotice extends StatelessWidget {
  const _SentNotice({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Mark(icon: Icons.mark_email_read_outlined),
        const SizedBox(height: 18),
        Text(
          'Check your email',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'If an account exists for that address, a reset link is on its way. Open it on this phone. The link expires in 30 minutes and works once.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('reset-email-done'),
          onPressed: onDone,
          child: const Text('Back to sign in'),
        ),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon, color: colorScheme.primary),
    );
  }
}
