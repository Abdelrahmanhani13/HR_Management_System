import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/utils/formatters.dart';

/// Circular initials avatar. The gradient is picked from the name, so the
/// same person always gets the same colour. Every pair is dark enough for
/// white text to stay readable.
class AvatarInitials extends StatelessWidget {
  const AvatarInitials({
    required this.name,
    super.key,
    this.size = 44,
    this.imageUrl,
  });

  final String name;
  final double size;

  /// Employee photo. When null, empty or it fails to load, the initials show.
  final String? imageUrl;

  static const List<List<Color>> _palettes = [
    [AppColors.navy, AppColors.primary],
    [AppColors.info, AppColors.navy],
    [AppColors.success, AppColors.navy],
    [AppColors.primary, AppColors.info],
  ];

  List<Color> get _colors {
    var hash = 0;
    for (final unit in name.trim().codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _palettes[hash % _palettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) return _initials();
    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _initials(),
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : _initials(),
      ),
    );
  }

  Widget _initials() {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: _colors,
        ),
      ),
      child: Text(
        AppFormat.initials(name),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}
