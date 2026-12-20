import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    required this.photoUrl,
    this.radius = 22,
    this.backgroundColor = const Color(0xFFDDF2FF),
    this.initialColor = const Color(0xFF218FD0),
  });

  final String name;
  final String photoUrl;
  final double radius;
  final Color backgroundColor;
  final Color initialColor;

  String get _initial {
    final trimmedName = name.trim();

    return trimmedName.isEmpty ? 'G' : trimmedName[0].toUpperCase();
  }

  String get _fullPhotoUrl {
    if (photoUrl.startsWith('http')) {
      return photoUrl;
    }

    return '${ApiService.baseUrl}$photoUrl';
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Text(
      _initial,
      style: TextStyle(
        color: initialColor,
        fontWeight: FontWeight.w700,
      ),
    );

    if (photoUrl.trim().isEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: fallback,
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      backgroundImage: NetworkImage(_fullPhotoUrl),
      onBackgroundImageError: (error, stackTrace) {
        debugPrint('PROFILE AVATAR LOAD ERROR: $error');
      },
      child: fallback,
    );
  }
}
