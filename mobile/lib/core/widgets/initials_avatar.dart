import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';

/// A round avatar with a person's initials ("Amira Ben Salah" -> "AB"), or an [icon]
/// for things that are not people (a bank, petty cash). Decorative: the name next to it
/// carries the meaning for screen readers.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, this.name, this.icon, this.size = 40});

  final String? name;
  final IconData? icon;
  final double size;

  static String initialsOf(String name) {
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && RegExp(r'[A-Za-zÀ-ÿ0-9]').hasMatch(w[0]))
        .toList();
    if (words.isEmpty) return '?';
    final first = words.first[0];
    final second = words.length > 1 ? words[1][0] : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = name;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: icon != null || n == null
            ? Icon(
                icon ?? Icons.person_outline,
                size: size * 0.5,
                color: c.onPrimaryContainer,
              )
            : Text(
                initialsOf(n),
                // The circle has a fixed size, so the initials don't follow the system font.
                textScaler: TextScaler.noScaling,
                maxLines: 1,
                softWrap: false,
                style: context.text.labelLarge?.copyWith(
                  color: c.onPrimaryContainer,
                  fontSize: size * 0.36,
                ),
              ),
      ),
    );
  }
}

/// Avatar + name on one line (e.g. the responsible user).
class PersonLabel extends StatelessWidget {
  const PersonLabel(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      InitialsAvatar(name: name, size: Sizes.icon + Space.xxs),
      const SizedBox(width: Space.xs),
      Flexible(child: Text(name)),
    ],
  );
}
