import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/category_style.dart';
import 'package:keepr/utils/format.dart';

bool _reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Small uppercase label used above values ("SMART TAG", "TYPICAL").
class KeeprLabel extends StatelessWidget {
  const KeeprLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: 11,
      letterSpacing: 1.1,
      fontWeight: FontWeight.w700,
      color: color ?? context.appColors.secondaryTextColor,
    ),
  );
}

/// Rounded status pill with a leading dot, such as "● Saved choice".
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White card with a thin border, matching the rest of Keepr.
class KeeprCard extends StatelessWidget {
  const KeeprCard({
    super.key,
    required this.child,
    this.onTap,
    this.inkKey,
    this.borderColor,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final VoidCallback? onTap;
  final Key? inkKey;
  final Color? borderColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surfaceColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor ?? colors.dividerColor),
      ),
      child: InkWell(
        key: inkKey,
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Square tile with a category's icon in its color.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key, this.size = 40});
  final String? category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = categoryStyle(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(style.icon, color: style.color, size: size * 0.52),
    );
  }
}

/// Shown while Smart Tag works. [stage] names the real step in progress.
class SmartTagProgress extends StatelessWidget {
  const SmartTagProgress({super.key, required this.stage});
  final String stage;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return KeeprCard(
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const KeeprLabel('Smart Tag'),
                const SizedBox(height: 2),
                Text(
                  stage,
                  key: const ValueKey('smart-tag-stage'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.primaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The Smart Tag result. The whole card applies the suggestion when tapped.
class SmartTagSuggestionCard extends StatelessWidget {
  const SmartTagSuggestionCard({
    super.key,
    required this.category,
    required this.sourceLabel,
    required this.caption,
    required this.onApply,
    this.modelScore,
  });

  final String category;
  final String sourceLabel;
  final String caption;
  final VoidCallback onApply;

  /// Informational classifier score; null for local suggestions, which have
  /// no model score.
  final double? modelScore;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final animate = !_reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
      child: KeeprCard(
        inkKey: const ValueKey('smart-tag-suggestion'),
        onTap: onApply,
        borderColor: colors.primaryColor.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryIcon(category),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const KeeprLabel('Smart Tag'),
                      const SizedBox(height: 2),
                      Text(
                        'Suggested: $category',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: colors.primaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Apply',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusPill(label: sourceLabel, color: colors.primaryColor),
                if (modelScore != null)
                  SizedBox(
                    width: 90,
                    child: _ScoreBar(score: modelScore!, animate: animate),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              caption,
              style: TextStyle(fontSize: 12, color: colors.secondaryTextColor),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.score, required this.animate});
  final double score;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0.0 : score, end: score),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 6,
          color: colors.primaryColor,
          backgroundColor: colors.highlightColor,
        ),
      ),
    );
  }
}

/// Summary of earlier amounts in one category, in centavos.
class SpendingStats {
  SpendingStats._(this.median, this.low, this.high);

  /// Returns null when [amounts] is empty.
  static SpendingStats? of(List<int> amounts) {
    if (amounts.isEmpty) return null;
    final sorted = [...amounts]..sort();
    int at(double p) {
      final i = (sorted.length - 1) * p;
      final lo = sorted[i.floor()];
      final hi = sorted[i.ceil()];
      return (lo + (hi - lo) * (i - i.floor())).round();
    }

    return SpendingStats._(at(0.5), at(0.25), at(0.75));
  }

  final int median;
  final int low;
  final int high;
}

/// Bars for the latest earlier amounts (oldest left) and this entry
/// (rightmost, in [highlight]), with a dashed median line.
class SpendingHistoryChart extends StatelessWidget {
  const SpendingHistoryChart({
    super.key,
    required this.newestFirst,
    required this.current,
    required this.highlight,
    this.height = 44,
  });

  final List<int> newestFirst;
  final int current;
  final Color highlight;
  final double height;

  static const maxBars = 12;

  @override
  Widget build(BuildContext context) {
    final earlier = newestFirst.take(maxBars).toList().reversed.toList();
    final stats = SpendingStats.of(newestFirst);
    final animate = !_reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _BarsPainter(
            earlier: earlier,
            current: current,
            median: stats?.median,
            progress: t,
            barColor: context.appColors.formFieldColor,
            highlight: highlight,
            lineColor: context.appColors.secondaryTextColor,
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.earlier,
    required this.current,
    required this.median,
    required this.progress,
    required this.barColor,
    required this.highlight,
    required this.lineColor,
  });

  final List<int> earlier;
  final int current;
  final int? median;
  final double progress;
  final Color barColor;
  final Color highlight;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [...earlier, current];
    final top = values.fold<int>(math.max(1, median ?? 0), math.max).toDouble();
    final count = values.length;
    const gap = 4.0;
    final width = math.max(2.0, (size.width - gap * (count - 1)) / count);
    final barWidth = math.min(width, 30.0);
    final total = barWidth * count + gap * (count - 1);
    var x = size.width - total;
    for (var i = 0; i < count; i++) {
      final last = i == count - 1;
      final h = math.max(3.0, size.height * values[i] / top * progress);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, barWidth, h),
          const Radius.circular(3),
        ),
        Paint()..color = last ? highlight : barColor,
      );
      x += barWidth + gap;
    }
    final m = median;
    if (m != null) {
      final y = size.height - size.height * m / top * progress;
      final paint = Paint()
        ..color = lineColor.withValues(alpha: 0.6)
        ..strokeWidth = 1;
      for (var dx = size.width - total; dx < size.width; dx += 6) {
        canvas.drawLine(
          Offset(dx, y),
          Offset(math.min(dx + 3, size.width), y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.progress != progress ||
      old.current != current ||
      old.median != median ||
      old.highlight != highlight ||
      old.barColor != barColor ||
      !listEquals(old.earlier, earlier);
}

/// "₱ 120.00 – ₱ 180.00" for the middle half of [stats].
String typicalRangeText(SpendingStats stats) =>
    '${formatPesoSigned(stats.low)} – ${formatPesoSigned(stats.high)}';
