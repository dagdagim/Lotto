import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import 'nati_card.dart';

/// Skeleton placeholder matching card geometry; disables shimmer animation
/// when user enables reduced motion.
class NatiSkeletonBox extends StatelessWidget {
  const NatiSkeletonBox({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.borderRadius = NatiRadii.borderSm,
  });

  final double height;
  final double width;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final reducedMotion = NatiMotion.isReducedMotion(context);

    final box = Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: colors.shimmerBase,
        borderRadius: borderRadius,
      ),
    );

    if (reducedMotion) {
      return box;
    }

    return Shimmer.fromColors(
      baseColor: colors.shimmerBase,
      highlightColor: colors.shimmerHighlight,
      child: box,
    );
  }
}

class NatiAuctionCardSkeleton extends StatelessWidget {
  const NatiAuctionCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const NatiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: NatiSkeletonBox(
              height: double.infinity,
              borderRadius: NatiRadii.borderSm,
            ),
          ),
          SizedBox(height: NatiSpacing.sm),
          NatiSkeletonBox(height: 18, width: 180),
          SizedBox(height: NatiSpacing.xs),
          NatiSkeletonBox(height: 14, width: 120),
          SizedBox(height: NatiSpacing.md),
          Row(
            children: [
              Expanded(child: NatiSkeletonBox(height: 36)),
              SizedBox(width: NatiSpacing.sm),
              Expanded(child: NatiSkeletonBox(height: 36)),
            ],
          ),
        ],
      ),
    );
  }
}
