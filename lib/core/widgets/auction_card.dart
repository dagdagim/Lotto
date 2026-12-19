import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/auctions/domain/models/auction.dart';
import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import '../theme/nati_typography.dart';
import '../utils/etb_formatter.dart';
import 'nati_motion_widgets.dart';
import 'nati_product_image.dart';

/// Brass used on ink plates (Super Bid). Ink plates are dark in both themes,
/// so this tone is shared.
const Color _brass = Color(0xFFD6AE63);

/// Rebuilds once a second for live countdowns.
mixin _SecondTicker<T extends StatefulWidget> on State<T> {
  Timer? _ticker;
  DateTime now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Duration remainingFor(Auction auction) {
    final remaining = auction.closesAt.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }
}

/// Paper card for the "Live right now" carousel: clean photograph, catalogue
/// number, and a two-column ledger for closing time and entry fee.
class LiveShowcaseAuctionCard extends StatefulWidget {
  const LiveShowcaseAuctionCard({
    super.key,
    required this.auction,
    required this.onTap,
    this.heroTag,
  });

  final Auction auction;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  State<LiveShowcaseAuctionCard> createState() =>
      _LiveShowcaseAuctionCardState();
}

class _LiveShowcaseAuctionCardState extends State<LiveShowcaseAuctionCard>
    with _SecondTicker {
  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final auction = widget.auction;
    final remaining = remainingFor(auction);
    final isUrgent =
        remaining > Duration.zero && remaining <= const Duration(hours: 6);

    return Semantics(
      button: true,
      label:
          '${auction.title}, lot ${auction.lotNumber}, closes in ${EtbFormatter.formatCountdown(remaining)}, entry ${auction.ticketPriceEtb} ETB',
      child: NatiTapScale(
        child: _Plate(
          color: colors.surface,
          border: colors.border,
          shadows: NatiElevation.softCard(brightness),
          onTap: widget.onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bounded = constraints.hasBoundedHeight;
              final media = NatiProductImage(
                assetOrUrl: auction.primaryImage,
                semanticLabel: auction.title,
                aspectRatio: bounded ? null : 4 / 3,
                borderRadius: BorderRadius.zero,
              );
              final stage = Stack(
                fit: bounded ? StackFit.expand : StackFit.loose,
                children: [
                  widget.heroTag != null
                      ? Hero(
                          tag: widget.heroTag!,
                          createRectTween: natiHeroRectTween,
                          child: media,
                        )
                      : media,
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _PhotoTag(
                      label: isUrgent ? 'CLOSING SOON' : 'LIVE',
                      dotColor: isUrgent ? colors.accent : colors.success,
                      glow: now.second.isEven,
                    ),
                  ),
                ],
              );

              return Column(
                mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bounded) Expanded(child: stage) else stage,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'LOT ${auction.lotNumber}  ·  ${auction.categoryLabel.toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NatiTypography.eyebrow(
                            color: colors.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          auction.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(height: 1.22),
                        ),
                        const SizedBox(height: 12),
                        Divider(height: 1, color: colors.border),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _LedgerCell(
                                label: 'CLOSES IN',
                                value: EtbFormatter.formatCountdown(remaining),
                                labelColor: colors.textTertiary,
                                valueColor: isUrgent
                                    ? colors.accentText
                                    : colors.textPrimary,
                              ),
                            ),
                            _LedgerCell(
                              label: 'ENTRY',
                              value: '${auction.ticketPriceEtb} ETB',
                              labelColor: colors.textTertiary,
                              valueColor: colors.textPrimary,
                              alignEnd: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The headline lot. A dark ink plate with brass detailing, serif title and a
/// three-column ledger: prize value, entry and participants.
class SuperBidShowcaseCard extends StatefulWidget {
  const SuperBidShowcaseCard({
    super.key,
    required this.auction,
    required this.onTap,
    this.heroTag,
  });

  final Auction auction;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  State<SuperBidShowcaseCard> createState() => _SuperBidShowcaseCardState();
}

class _SuperBidShowcaseCardState extends State<SuperBidShowcaseCard>
    with _SecondTicker {
  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final auction = widget.auction;
    final remaining = remainingFor(auction);
    final ink = colors.inkDark;
    final onInk = colors.onInkDark;

    return Semantics(
      button: true,
      label:
          'Super Bid, lot ${auction.lotNumber}, ${auction.title}, prize value ${EtbFormatter.formatWholeEtb(auction.retailValueEtb)}, ${auction.ticketPriceEtb} ETB entry, closes in ${EtbFormatter.formatCountdown(remaining)}',
      child: NatiTapScale(
        child: _Plate(
          color: ink,
          border: _brass.withValues(alpha: 0.34),
          shadows: NatiElevation.softCard(brightness),
          onTap: widget.onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bounded = constraints.hasBoundedHeight;
              final media = NatiProductImage(
                assetOrUrl: auction.primaryImage,
                semanticLabel: auction.title,
                aspectRatio: bounded ? null : 4 / 3,
                borderRadius: BorderRadius.zero,
              );
              final stage = Stack(
                fit: bounded ? StackFit.expand : StackFit.loose,
                children: [
                  widget.heroTag != null
                      ? Hero(
                          tag: widget.heroTag!,
                          createRectTween: natiHeroRectTween,
                          child: media,
                        )
                      : media,
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 96,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [ink.withValues(alpha: 0), ink],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    child: _PhotoTag(
                      label: 'SUPER BID  ·  LOT ${auction.lotNumber}',
                      icon: LucideIcons.crown,
                      foreground: _brass,
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: _PhotoTag(
                      label: EtbFormatter.formatCountdown(remaining),
                      dotColor: colors.accent,
                      glow: now.second.isEven,
                    ),
                  ),
                ],
              );

              return Column(
                mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bounded) Expanded(child: stage) else stage,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          auction.categoryLabel.toUpperCase(),
                          style: NatiTypography.eyebrow(color: _brass),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          auction.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: NatiTypography.serif(
                            fontSize: 30,
                            color: onInk,
                            height: 1.04,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          auction.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: onInk.withValues(alpha: 0.64),
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Divider(
                          height: 1,
                          color: onInk.withValues(alpha: 0.12),
                        ),
                        const SizedBox(height: 14),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 5,
                                child: _LedgerCell(
                                  label: 'PRIZE VALUE',
                                  value: EtbFormatter.formatWholeEtb(
                                    auction.retailValueEtb,
                                  ),
                                  labelColor: onInk.withValues(alpha: 0.5),
                                  valueColor: _brass,
                                ),
                              ),
                              _RuleV(color: onInk.withValues(alpha: 0.12)),
                              Expanded(
                                flex: 3,
                                child: _LedgerCell(
                                  label: 'ENTRY',
                                  value: '${auction.ticketPriceEtb} ETB',
                                  labelColor: onInk.withValues(alpha: 0.5),
                                  valueColor: onInk,
                                ),
                              ),
                              _RuleV(color: onInk.withValues(alpha: 0.12)),
                              Expanded(
                                flex: 3,
                                child: _LedgerCell(
                                  label: 'JOINED',
                                  value: _groupThousands(
                                    auction
                                        .aggregateStats
                                        .uniqueParticipantsCount,
                                  ),
                                  labelColor: onInk.withValues(alpha: 0.5),
                                  valueColor: onInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Short-stay lots. Ink plate where the countdown is the headline and a thin
/// vermilion rule shows how much of the flash window is left.
class FlashShowcaseAuctionCard extends StatefulWidget {
  const FlashShowcaseAuctionCard({
    super.key,
    required this.auction,
    required this.onTap,
    this.heroTag,
  });

  final Auction auction;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  State<FlashShowcaseAuctionCard> createState() =>
      _FlashShowcaseAuctionCardState();
}

class _FlashShowcaseAuctionCardState extends State<FlashShowcaseAuctionCard>
    with _SecondTicker {
  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final auction = widget.auction;
    final remaining = remainingFor(auction);
    final onInk = colors.onInkDark;

    return Semantics(
      button: true,
      label:
          'Flash lot ${auction.lotNumber}, ${auction.title}, ${EtbFormatter.formatCountdown(remaining)} remaining, ${auction.ticketPriceEtb} ETB entry',
      child: NatiTapScale(
        child: _Plate(
          color: colors.inkDark,
          border: Colors.white.withValues(alpha: 0.06),
          shadows: NatiElevation.softCard(brightness),
          onTap: widget.onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bounded = constraints.hasBoundedHeight;
              final media = NatiProductImage(
                assetOrUrl: auction.primaryImage,
                semanticLabel: auction.title,
                aspectRatio: bounded ? null : 4 / 3,
                borderRadius: BorderRadius.zero,
              );
              final stage = Stack(
                fit: bounded ? StackFit.expand : StackFit.loose,
                children: [
                  widget.heroTag != null
                      ? Hero(
                          tag: widget.heroTag!,
                          createRectTween: natiHeroRectTween,
                          child: media,
                        )
                      : media,
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _PhotoTag(
                      label: auction.isAdminFlash ? 'FLASH DROP' : 'FLASH',
                      icon: LucideIcons.zap,
                      background: colors.accent,
                      foreground: Colors.white,
                    ),
                  ),
                ],
              );

              return Column(
                mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bounded) Expanded(child: stage) else stage,
                  _WindowRule(
                    ratio: auction.flashRemainingRatio,
                    color: colors.accent,
                    track: Colors.white.withValues(alpha: 0.08),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ENDS IN  ·  LOT ${auction.lotNumber}',
                          style: NatiTypography.eyebrow(
                            color: onInk.withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                EtbFormatter.formatCountdown(remaining),
                                maxLines: 1,
                                style: NatiTypography.tabular(
                                  textTheme.titleLarge!.copyWith(
                                    color: onInk,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: -0.5,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '${auction.ticketPriceEtb} ETB entry',
                                style: textTheme.labelSmall?.copyWith(
                                  color: onInk.withValues(alpha: 0.7),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          auction.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            color: onInk.withValues(alpha: 0.9),
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Catalogue plate used in grids: photograph, lot number, title, and a ledger
/// row with prize value and entry fee.
class AuctionCard extends StatelessWidget {
  const AuctionCard({
    super.key,
    required this.auction,
    required this.onTap,
    this.compact = false,
    this.heroTag,
  });

  final Auction auction;
  final VoidCallback onTap;
  final bool compact;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final pad = compact ? 14.0 : 18.0;

    final image = NatiProductImage(
      assetOrUrl: auction.primaryImage,
      semanticLabel: auction.title,
      aspectRatio: compact ? 0.95 : 1.1,
      borderRadius: BorderRadius.zero,
    );

    final body = Padding(
      padding: EdgeInsets.fromLTRB(pad, compact ? 12 : 16, pad, pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: compact
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                compact
                    ? 'LOT ${auction.lotNumber}'
                    : 'LOT ${auction.lotNumber}  ·  ${auction.categoryLabel.toUpperCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: NatiTypography.eyebrow(color: colors.textTertiary),
              ),
              const SizedBox(height: 5),
              Text(
                auction.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: compact ? 15 : 17,
                  height: 1.24,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 16),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(height: 1, color: colors.border),
              const SizedBox(height: 9),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _LedgerCell(
                      label: 'WORTH',
                      value: EtbFormatter.formatWholeEtb(
                        auction.retailValueEtb,
                      ),
                      labelColor: colors.textTertiary,
                      valueColor: colors.textPrimary,
                      compact: compact,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _LedgerCell(
                    label: 'ENTRY',
                    value: '${auction.ticketPriceEtb}',
                    labelColor: colors.textTertiary,
                    valueColor: auction.isAcceptingBids
                        ? colors.accentText
                        : colors.textTertiary,
                    alignEnd: true,
                    compact: compact,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label:
          '${auction.title}, lot ${auction.lotNumber}, retail value ${EtbFormatter.formatWholeEtb(auction.retailValueEtb)}, ${auction.ticketPriceEtb} ETB ticket',
      child: NatiTapScale(
        child: _Plate(
          color: colors.surface,
          border: colors.border,
          shadows: NatiElevation.softCard(brightness),
          radius: NatiRadii.borderLg,
          onTap: onTap,
          child: Column(
            mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  heroTag != null
                      ? Hero(
                          tag: heroTag!,
                          createRectTween: natiHeroRectTween,
                          child: image,
                        )
                      : image,
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _CompactTopPill(auction: auction),
                  ),
                ],
              ),
              if (compact) Expanded(child: body) else body,
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactTopPill extends StatelessWidget {
  const _CompactTopPill({required this.auction});

  final Auction auction;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;

    if (auction.status == AuctionStatus.completed) {
      return _PhotoTag(
        label: 'CLOSED',
        icon: LucideIcons.lock,
        background: colors.surface.withValues(alpha: 0.92),
        foreground: colors.textSecondary,
      );
    }
    if (auction.status == AuctionStatus.upcoming) {
      return const _PhotoTag(label: 'OPENS SOON');
    }
    if (auction.isFlash) {
      return _PhotoTag(
        label: EtbFormatter.formatCountdown(
          auction.closesAt.difference(DateTime.now()),
        ),
        icon: LucideIcons.zap,
        background: colors.accent,
        foreground: Colors.white,
      );
    }
    if (auction.isSuper) {
      return const _PhotoTag(
        label: 'SUPER',
        icon: LucideIcons.crown,
        foreground: _brass,
      );
    }
    return _PhotoTag(label: 'LIVE', dotColor: colors.success);
  }
}

// ---------------------------------------------------------------------------
// Shared building blocks
// ---------------------------------------------------------------------------

/// Rounded, clipped card surface with ink ripple.
class _Plate extends StatelessWidget {
  const _Plate({
    required this.color,
    required this.border,
    required this.shadows,
    required this.onTap,
    required this.child,
    this.radius = NatiRadii.borderXl,
  });

  final Color color;
  final Color border;
  final List<BoxShadow> shadows;
  final VoidCallback onTap;
  final Widget child;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: Border.all(color: border, width: 1),
        boxShadow: shadows,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

/// Small rectangular tag printed over a photograph.
class _PhotoTag extends StatelessWidget {
  const _PhotoTag({
    required this.label,
    this.icon,
    this.dotColor,
    this.glow = false,
    this.background,
    this.foreground,
  });

  final String label;
  final IconData? icon;
  final Color? dotColor;
  final bool glow;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? const Color(0xFF17150F).withValues(alpha: 0.78),
        borderRadius: NatiRadii.borderXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            _LiveDot(color: dotColor!, glow: glow),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 11.5, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            maxLines: 1,
            style: NatiTypography.eyebrow(
              color: fg,
              fontSize: 10.5,
            ).copyWith(letterSpacing: 1.0),
          ),
        ],
      ),
    );
  }
}

/// Status dot. [glow] is toggled by the card's one-second tick so the halo
/// breathes without a perpetual animation controller.
class _LiveDot extends StatelessWidget {
  const _LiveDot({required this.color, this.glow = false});

  final Color color;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: NatiMotion.effectiveDuration(
        context,
        const Duration(milliseconds: 700),
      ),
      curve: Curves.easeOut,
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: glow ? 0.0 : 0.45),
            spreadRadius: glow ? 4 : 0,
          ),
        ],
      ),
    );
  }
}

/// Two-line ledger entry: small-caps label over a tabular value.
class _LedgerCell extends StatelessWidget {
  const _LedgerCell({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    this.alignEnd = false,
    this.compact = false,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final bool alignEnd;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          style: NatiTypography.eyebrow(color: labelColor, fontSize: 9.5),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: NatiTypography.tabular(
              textTheme.titleMedium!.copyWith(
                color: valueColor,
                fontSize: compact ? 13.5 : 15,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RuleV extends StatelessWidget {
  const _RuleV({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: color,
    );
  }
}

/// Thin progress rule for the flash window.
class _WindowRule extends StatelessWidget {
  const _WindowRule({
    required this.ratio,
    required this.color,
    required this.track,
  });

  final double ratio;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      width: double.infinity,
      color: track,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: ratio,
        child: ColoredBox(color: color),
      ),
    );
  }
}

String _groupThousands(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
