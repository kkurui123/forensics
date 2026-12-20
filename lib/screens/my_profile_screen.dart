import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'guard_help_screen.dart';
import 'notification_controls_screen.dart';
import 'role_screen.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({
    super.key,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.zone,
    required this.profilePhotoUrl,
  });

  final String fullName;
  final String email;
  final String phone;
  final String zone;
  final String profilePhotoUrl;

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  static const Color _background = Color(0xFF17212B);
  static const Color _card = Color(0xFF232F3D);
  static const Color _cardDivider = Color(0xFF2E3D4D);
  static const Color _accent = Color(0xFF5EB5F7);
  static const Color _muted = Color(0xFF8FA3B4);

  final ImagePicker _imagePicker = ImagePicker();

  late String _fullName;
  late String _email;
  late String _phone;
  late String _zone;
  late String _profilePhotoUrl;

  bool _isUploadingPhoto = false;
  bool _isSavingProfile = false;

  @override
  void initState() {
    super.initState();

    _fullName = widget.fullName;
    _email = widget.email;
    _phone = widget.phone;
    _zone = widget.zone;
    _profilePhotoUrl = widget.profilePhotoUrl;
  }

  String get _initial {
    final name = _fullName.trim();

    return name.isEmpty ? 'G' : name[0].toUpperCase();
  }

  void _openNotificationControls() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const NotificationControlsScreen(),
      ),
    );
  }

  void _openHelp() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const GuardHelpScreen(),
      ),
    );
  }

  Future<void> _editProfileField({
    required String title,
    required String label,
    required String currentValue,
    required bool isEmail,
    required Future<void> Function(
      String value,
    ) onSave,
  }) async {
    final controller = TextEditingController(
      text: currentValue,
    );

    final formKey = GlobalKey<FormState>();

    final newValue = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _card,
          title: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
            ),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              keyboardType:
                  isEmail ? TextInputType.emailAddress : TextInputType.text,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
              ),
              cursorColor: Colors.black,
              decoration: InputDecoration(
                labelText: label,
                labelStyle: const TextStyle(
                  color: Colors.black54,
                ),
                floatingLabelStyle: const TextStyle(
                  color: Colors.black87,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                  borderSide: const BorderSide(
                    color: Color(
                      0xFF1673B8,
                    ),
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                  borderSide: const BorderSide(
                    color: Color(
                      0xFFD32F2F,
                    ),
                  ),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                  borderSide: const BorderSide(
                    color: Color(
                      0xFFD32F2F,
                    ),
                    width: 1.5,
                  ),
                ),
                errorStyle: const TextStyle(
                  color: Color(
                    0xFFD32F2F,
                  ),
                ),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';

                if (text.isEmpty) {
                  return 'Enter $label.';
                }

                if (isEmail && !text.contains('@')) {
                  return 'Enter a valid email address.';
                }

                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: _accent,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (!formKey.currentState!.validate()) {
                  return;
                }

                Navigator.of(
                  dialogContext,
                ).pop(
                  controller.text.trim(),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newValue == null || newValue == currentValue) {
      return;
    }

    await onSave(newValue);
  }

  Future<void> _updateFullName(
    String value,
  ) async {
    await _saveProfile(
      fullName: value,
    );
  }

  Future<void> _updateEmail(
    String value,
  ) async {
    await _saveProfile(
      email: value,
    );
  }

  Future<void> _updatePhone(
    String value,
  ) async {
    await _saveProfile(
      phone: value,
    );
  }

  Future<void> _saveProfile({
    String? fullName,
    String? email,
    String? phone,
  }) async {
    if (_isSavingProfile) {
      return;
    }

    setState(() {
      _isSavingProfile = true;
    });

    try {
      final updatedUser = await ApiService.instance.updateProfile(
        fullName: fullName ?? _fullName,
        email: email ?? _email,
        phone: phone ?? _phone,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _fullName = (updatedUser['full_name'] ?? _fullName).toString();
        _email = (updatedUser['email'] ?? _email).toString();
        _phone = (updatedUser['phone'] ?? _phone).toString();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: _card,
          content: Text(
            'Profile updated successfully.',
            style: TextStyle(
              color: Colors.white,
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not update your profile. '
              'Please try again.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _card,
          content: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingProfile = false;
        });
      }
    }
  }

  Future<void> _changeProfilePhoto() async {
    if (_isUploadingPhoto) {
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                height: 14,
              ),
              const Text(
                'Change profile photo',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(
                height: 10,
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: _accent,
                ),
                title: const Text(
                  'Choose from gallery',
                  style: TextStyle(
                    color: Colors.white,
                  ),
                ),
                onTap: () => Navigator.pop(
                  sheetContext,
                  ImageSource.gallery,
                ),
              ),
              if (!kIsWeb)
                ListTile(
                  leading: const Icon(
                    Icons.photo_camera_outlined,
                    color: _accent,
                  ),
                  title: const Text(
                    'Take photo',
                    style: TextStyle(
                      color: Colors.white,
                    ),
                  ),
                  onTap: () => Navigator.pop(
                    sheetContext,
                    ImageSource.camera,
                  ),
                ),
              const SizedBox(
                height: 10,
              ),
            ],
          ),
        );
      },
    );

    if (source == null) {
      return;
    }

    try {
      final selectedFile = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );

      if (selectedFile == null) {
        return;
      }

      setState(() {
        _isUploadingPhoto = true;
      });

      if (!mounted) {
        return;
      }

      final photoUrl = await ApiService.instance.uploadProfilePhoto(
        selectedFile.path,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _profilePhotoUrl = photoUrl;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: _card,
          content: Text(
            'Profile photo updated.',
            style: TextStyle(
              color: Colors.white,
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      final message = error is ApiException
          ? error.message
          : 'Could not update your profile photo.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _card,
          content: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _card,
          title: const Text(
            'Logout',
            style: TextStyle(
              color: Colors.white,
            ),
          ),
          content: const Text(
            'Are you sure you want to log out?',
            style: TextStyle(
              color: _muted,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(
                context,
                false,
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: _accent,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(
                  0xFFEF5350,
                ),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(
                context,
                true,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await ApiService.instance.logout();

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const RoleScreen(),
      ),
      (route) => false,
    );
  }

  Widget _profilePhoto() {
    final photoUrl = _profilePhotoUrl;

    final fallback = Center(
      child: Text(
        _initial,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 48,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    if (photoUrl.isEmpty) {
      return fallback;
    }

    final fullUrl = photoUrl.startsWith('http')
        ? photoUrl
        : '${ApiService.baseUrl}$photoUrl';

    return Image.network(
      fullUrl,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return fallback;
      },
    );
  }

  Widget _avatar() {
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        Container(
          width: 136,
          height: 136,
          decoration: BoxDecoration(
            color: const Color(
              0xFF3D6E8F,
            ),
            shape: BoxShape.circle,
            border: Border.all(
              color: _background,
              width: 5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: _profilePhoto(),
        ),
        Material(
          color: const Color(
            0xFF3390EC,
          ),
          shape: const CircleBorder(),
          child: _isUploadingPhoto
              ? const Padding(
                  padding: EdgeInsets.all(
                    11,
                  ),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                )
              : IconButton(
                  tooltip: 'Change profile photo',
                  onPressed: _changeProfilePhoto,
                  icon: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _section({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            18,
            0,
            18,
            8,
          ),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: _muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(
              14,
            ),
          ),
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _editableRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _cardDivider,
          ),
        ),
      ),
      child: Material(
        color: _card,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Icon(
            icon,
            color: _muted,
            size: 24,
          ),
          title: Text(
            value.isEmpty ? 'Not provided' : value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(
              top: 3,
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: _muted,
                fontSize: 13,
              ),
            ),
          ),
          trailing: _isSavingProfile
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _accent,
                  ),
                )
              : const Icon(
                  Icons.edit_outlined,
                  color: _accent,
                  size: 22,
                ),
          onTap: _isSavingProfile ? null : onTap,
        ),
      ),
    );
  }

  Widget _readOnlyRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _cardDivider,
          ),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        leading: Icon(
          icon,
          color: _muted,
          size: 24,
        ),
        title: Text(
          value.isEmpty ? 'Not provided' : value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(
            top: 3,
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 13,
            ),
          ),
        ),
        trailing: const Icon(
          Icons.lock_outline_rounded,
          color: _muted,
          size: 20,
        ),
      ),
    );
  }

  Widget _actionRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color iconColor = _accent,
  }) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _cardDivider,
          ),
        ),
      ),
      child: Material(
        color: _card,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Icon(
            icon,
            color: iconColor,
            size: 26,
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(
              top: 3,
            ),
            child: Text(
              subtitle,
              style: const TextStyle(
                color: _muted,
                fontSize: 13,
              ),
            ),
          ),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            color: _muted,
          ),
          onTap: onTap,
        ),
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
        title: const Text(
          'My Profile',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          14,
          8,
          14,
          24,
        ),
        children: [
          const SizedBox(height: 8),
          Center(
            child: _avatar(),
          ),
          const SizedBox(height: 18),
          Text(
            _fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _zone,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _muted,
              fontSize: 15,
            ),
          ),
          const SizedBox(
            height: 28,
          ),
          _section(
            title: 'Account',
            children: [
              _editableRow(
                icon: Icons.person_outline_rounded,
                label: 'Full name',
                value: _fullName,
                onTap: () {
                  _editProfileField(
                    title: 'Edit full name',
                    label: 'Full name',
                    currentValue: _fullName,
                    isEmail: false,
                    onSave: _updateFullName,
                  );
                },
              ),
              _editableRow(
                icon: Icons.email_outlined,
                label: 'Email',
                value: _email,
                onTap: () {
                  _editProfileField(
                    title: 'Edit email',
                    label: 'Email',
                    currentValue: _email,
                    isEmail: true,
                    onSave: _updateEmail,
                  );
                },
              ),
              _editableRow(
                icon: Icons.phone_outlined,
                label: 'Phone number',
                value: _phone,
                onTap: () {
                  _editProfileField(
                    title: 'Edit phone number',
                    label: 'Phone number',
                    currentValue: _phone,
                    isEmail: false,
                    onSave: _updatePhone,
                  );
                },
              ),
              _readOnlyRow(
                icon: Icons.location_on_outlined,
                label: 'Zone cannot be changed',
                value: _zone,
              ),
            ],
          ),
          const SizedBox(
            height: 26,
          ),
          _section(
            title: 'Settings',
            children: [
              _actionRow(
                icon: Icons.notifications_outlined,
                title: 'Notification Controls',
                subtitle: 'Manage message alerts',
                onTap: _openNotificationControls,
              ),
              _actionRow(
                icon: Icons.help_outline_rounded,
                title: 'Help & Support',
                subtitle: 'Learn how to use SecureChat',
                onTap: _openHelp,
              ),
            ],
          ),
          const SizedBox(
            height: 26,
          ),
          _section(
            title: 'Session',
            children: [
              _actionRow(
                icon: Icons.logout_rounded,
                title: 'Logout',
                subtitle: 'Sign out of this device',
                iconColor: const Color(
                  0xFFEF5350,
                ),
                onTap: _isUploadingPhoto || _isSavingProfile ? () {} : _logout,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
