import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

/// Product photography container that reserves explicit aspect ratio to prevent
/// layout shifts and gracefully renders bundled JPG/PNG, SVG studio assets, or
/// network images when configured.
class NatiProductImage extends StatelessWidget {
  const NatiProductImage({
    super.key,
    required this.assetOrUrl,
    required this.semanticLabel,
    this.aspectRatio = 16 / 10,
    this.borderRadius = NatiRadii.borderSm,
    this.fit = BoxFit.cover,
  });

  final String assetOrUrl;
  final String semanticLabel;
  final double? aspectRatio;
  final BorderRadius borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final clipped = ClipRRect(
      borderRadius: borderRadius,
      child: ColoredBox(
        color: colors.productBackdrop,
        child: _buildMedia(colors),
      ),
    );

    return Semantics(
      image: true,
      label: semanticLabel,
      child: aspectRatio != null
          ? AspectRatio(aspectRatio: aspectRatio!, child: clipped)
          : SizedBox.expand(child: clipped),
    );
  }

  Widget _buildMedia(NatiColors colors) {
    if (assetOrUrl.startsWith('http://') || assetOrUrl.startsWith('https://')) {
      return Image.network(
        assetOrUrl,
        fit: fit,
        errorBuilder: (_, __, ___) => _FallbackPlaceholder(colors: colors),
      );
    }

    if (assetOrUrl.toLowerCase().endsWith('.svg')) {
      return SvgPicture.asset(
        assetOrUrl,
        fit: fit,
        placeholderBuilder: (_) => _FallbackPlaceholder(colors: colors),
      );
    }

    return Image.asset(
      assetOrUrl,
      fit: fit,
      errorBuilder: (_, __, ___) => _FallbackPlaceholder(colors: colors),
    );
  }
}

class _FallbackPlaceholder extends StatelessWidget {
  const _FallbackPlaceholder({required this.colors});

  final NatiColors colors;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        LucideIcons.package,
        size: NatiIconSizes.xl,
        color: colors.textTertiary,
      ),
    );
  }
}
