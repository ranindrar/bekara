import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../domain/profile_rules.dart';

/// Rounded tile with the user's initials (no photo upload in this app).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.name, {super.key, this.size = 48});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: p.heroGradient,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          color: p.heroInk,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.4,
        ),
      ),
    );
  }
}
