import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Фото рослини: asset із застосунку, файл у хмарному сховищі (HTTPS) або
/// заглушка з листком. Мережеві фото кешуються на пристрої (cached_network_image),
/// тож повторно не завантажуються й показуються без мережі.
class PlantImage extends StatelessWidget {
  final String? source;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  const PlantImage(
    this.source, {
    super.key,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: AppColors.surfaceVariant,
      alignment: Alignment.center,
      child: Icon(Icons.eco, color: AppColors.primary.withValues(alpha: 0.6), size: 32),
    );
    final src = source;
    final Widget image = src == null || src.isEmpty
        ? placeholder
        : src.startsWith('http')
            ? CachedNetworkImage(
                imageUrl: src,
                width: width,
                height: height,
                fit: BoxFit.cover,
                fadeInDuration: const Duration(milliseconds: 200),
                placeholder: (_, _) => Container(width: width, height: height, color: AppColors.surfaceVariant),
                errorWidget: (_, _, _) => placeholder,
              )
            : Image.asset(src, width: width, height: height, fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder);
    return ClipRRect(borderRadius: borderRadius, child: image);
  }
}
