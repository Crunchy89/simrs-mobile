import 'package:flutter/material.dart';
import 'package:simrs_mobile/services/auth_api.dart';
import 'package:simrs_mobile/widgets/form_card_page.dart';

class EditProfileView extends StatefulWidget {
  const EditProfileView({
    super.key,
    required this.token,
    required this.authApi,
    required this.profile,
  });

  final String token;
  final AuthApi authApi;
  final StaffProfile profile;

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstName = TextEditingController(
    text: widget.profile.firstname,
  );
  late final TextEditingController _lastName = TextEditingController(
    text: widget.profile.lastname,
  );
  bool _saving = false;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _saving) {
      return;
    }
    setState(() => _saving = true);
    final result = await widget.authApi.updateProfile(
      widget.token,
      firstname: _firstName.text.trim(),
      lastname: _lastName.text.trim(),
      password: '',
      passwordConfirm: '',
    );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) {
      Navigator.of(context).pop(true);
    }
  }

  String? _nameError(String? value, String label) {
    final name = (value ?? '').trim();
    if (name.length < 3 || name.length > 50) {
      return '$label minimal 3 karakter';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormCardPage(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit profile',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.profile.email,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              key: const Key('firstname-field'),
              controller: _firstName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nama depan'),
              validator: (value) => _nameError(value, 'Nama depan'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('lastname-field'),
              controller: _lastName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Nama belakang'),
              validator: (value) => _nameError(value, 'Nama belakang'),
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('save-profile-button'),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Menyimpan…' : 'Ubah Data'),
            ),
          ],
        ),
      ),
    );
  }
}
