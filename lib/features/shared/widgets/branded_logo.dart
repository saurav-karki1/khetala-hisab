import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'package:digital_khetala_hisab_kitab/core/theme/app_theme.dart';

/// A custom-painted, animated brand emblem for Digital Khetala Hisab-Kitab.
///
/// Features:
///  - A green-bound agricultural ledger book with ruled work-record lines.
///  - A vibrant agricultural sprout/leaf motif representing farming ("khetala").
///  - A subtle golden NPR coin with the authentic "रू" currency symbol.
///  - Smooth, lightweight native micro-animations (sprout sway & coin gleam).
///  - Automatic adaptation to dark mode, light mode, and reduced-motion preferences.
class BrandedLogo extends StatefulWidget {
  final double size;
  final bool animate;

  const BrandedLogo({super.key, this.size = 120, this.animate = true});

  @override
  State<BrandedLogo> createState() => _BrandedLogoState();
}

class _BrandedLogoState extends State<BrandedLogo>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  bool _shouldDisableAnimations(BuildContext context) {
    final isReducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final isTestEnvironment = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('Test');
    return isReducedMotion || isTestEnvironment;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    final isTest = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    if (widget.animate && !isTest) {
      _controller.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = _shouldDisableAnimations(context);
    if (disableAnimations || !widget.animate) {
      if (_controller.isAnimating) {
        _controller.stop();
        _controller.value = 0.0;
      }
    } else if (!_controller.isAnimating && widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant BrandedLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnimations = _shouldDisableAnimations(context);
    if (widget.animate != oldWidget.animate) {
      if (widget.animate && !disableAnimations) {
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = _shouldDisableAnimations(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (disableAnimations || !widget.animate) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _BrandedLogoPainter(animationProgress: 0.0, isDark: isDark),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _BrandedLogoPainter(
              animationProgress: _controller.value,
              isDark: isDark,
            ),
          ),
        );
      },
    );
  }
}

class _BrandedLogoPainter extends CustomPainter {
  final double animationProgress;
  final bool isDark;

  _BrandedLogoPainter({required this.animationProgress, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 120.0;
    final center = Offset(size.width / 2, size.height / 2);

    // -------------------------------------------------------------------------
    // 0. Soft background ambient aura
    // -------------------------------------------------------------------------
    final auraRadius = 52.0 * s;
    final pulseScale = 1.0 + math.sin(animationProgress * 2 * math.pi) * 0.05;
    final auraPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              (isDark ? const Color(0xFF2E7D32) : AppTheme.primarySeed)
                  .withValues(alpha: isDark ? 0.22 : 0.12),
              Colors.transparent,
            ],
            stops: const [0.5, 1.0],
          ).createShader(
            Rect.fromCircle(center: center, radius: auraRadius * pulseScale),
          );
    canvas.drawCircle(center, auraRadius * pulseScale, auraPaint);

    // -------------------------------------------------------------------------
    // 1. Ledger Cover & Pages
    // -------------------------------------------------------------------------
    final ledgerLeft = center.dx - 36 * s;
    final ledgerTop = center.dy - 24 * s;
    final ledgerWidth = 68 * s;
    final ledgerHeight = 56 * s;

    // Outer Cover (Deep Agricultural Green)
    final coverRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(ledgerLeft, ledgerTop, ledgerWidth, ledgerHeight),
      Radius.circular(8 * s),
    );
    final coverPaint = Paint()
      ..color = isDark ? const Color(0xFF133E26) : AppTheme.primarySeed
      ..style = PaintingStyle.fill;
    canvas.drawRRect(coverRect, coverPaint);

    // Cover edge highlight / shadow
    final coverBorderPaint = Paint()
      ..color = isDark ? const Color(0xFF2D6A4F) : const Color(0xFF144D2E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * s;
    canvas.drawRRect(coverRect, coverBorderPaint);

    // Ledger Spine on Left
    final spineWidth = 9 * s;
    final spineRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(ledgerLeft, ledgerTop, spineWidth, ledgerHeight),
      topLeft: Radius.circular(8 * s),
      bottomLeft: Radius.circular(8 * s),
    );
    final spinePaint = Paint()
      ..color = isDark ? const Color(0xFF0D2818) : const Color(0xFF144A2D)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(spineRect, spinePaint);

    // Spine stitches
    final stitchPaint = Paint()
      ..color = isDark ? const Color(0xFF52B788) : const Color(0xFF74C69D)
      ..strokeWidth = 1.5 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(ledgerLeft + 4.5 * s, ledgerTop + 14 * s),
      Offset(ledgerLeft + 4.5 * s, ledgerTop + 20 * s),
      stitchPaint,
    );
    canvas.drawLine(
      Offset(ledgerLeft + 4.5 * s, ledgerTop + 36 * s),
      Offset(ledgerLeft + 4.5 * s, ledgerTop + 42 * s),
      stitchPaint,
    );

    // Inner Ledger Page (Parchment Ivory)
    final pageLeft = ledgerLeft + spineWidth + 2 * s;
    final pageTop = ledgerTop + 4 * s;
    final pageWidth = ledgerWidth - spineWidth - 6 * s;
    final pageHeight = ledgerHeight - 8 * s;

    final pageRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(pageLeft, pageTop, pageWidth, pageHeight),
      Radius.circular(4 * s),
    );
    final pagePaint = Paint()
      ..color = isDark ? const Color(0xFF1E2B22) : const Color(0xFFFBFBF7)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(pageRect, pagePaint);

    // Ledger Ruled Lines (representing recorded work entries)
    final linePaint = Paint()
      ..color = isDark ? const Color(0xFF3B5242) : const Color(0xFFC7D7CA)
      ..strokeWidth = 1.2 * s
      ..strokeCap = StrokeCap.round;

    final lineStartX = pageLeft + 6 * s;
    final lineEndX = pageLeft + pageWidth - 6 * s;

    canvas.drawLine(
      Offset(lineStartX, pageTop + 10 * s),
      Offset(lineEndX - 6 * s, pageTop + 10 * s),
      linePaint,
    );
    canvas.drawLine(
      Offset(lineStartX, pageTop + 18 * s),
      Offset(lineEndX, pageTop + 18 * s),
      linePaint,
    );
    canvas.drawLine(
      Offset(lineStartX, pageTop + 26 * s),
      Offset(lineEndX - 10 * s, pageTop + 26 * s),
      linePaint,
    );
    canvas.drawLine(
      Offset(lineStartX, pageTop + 34 * s),
      Offset(lineEndX - 14 * s, pageTop + 34 * s),
      linePaint,
    );

    // Bookmark Ribbon (Golden Harvest Amber)
    final ribbonX = ledgerLeft + spineWidth + 14 * s;
    final ribbonPath = Path()
      ..moveTo(ribbonX, ledgerTop + 2 * s)
      ..lineTo(ribbonX + 5 * s, ledgerTop + 2 * s)
      ..lineTo(ribbonX + 5 * s, ledgerTop + pageHeight + 8 * s)
      ..lineTo(ribbonX + 2.5 * s, ledgerTop + pageHeight + 5 * s)
      ..lineTo(ribbonX, ledgerTop + pageHeight + 8 * s)
      ..close();
    final ribbonPaint = Paint()
      ..color = AppTheme.accentSeed
      ..style = PaintingStyle.fill;
    canvas.drawPath(ribbonPath, ribbonPaint);

    // -------------------------------------------------------------------------
    // 2. Agricultural Sprout / Leaf Motif
    // -------------------------------------------------------------------------
    canvas.save();
    // Anchor sway at sprout base atop the ledger
    final sproutAnchor = Offset(center.dx - 10 * s, ledgerTop - 2 * s);
    final swayAngle = math.sin(animationProgress * 2 * math.pi) * 0.08;
    canvas.translate(sproutAnchor.dx, sproutAnchor.dy);
    canvas.rotate(swayAngle);

    // Stem
    final stemPath = Path()
      ..moveTo(0, 0)
      ..cubicTo(2 * s, -8 * s, 6 * s, -14 * s, 10 * s, -20 * s);
    final stemPaint = Paint()
      ..color = isDark ? const Color(0xFF4ADE80) : const Color(0xFF22C55E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(stemPath, stemPaint);

    // Left Leaf (Larger)
    final leftLeafPath = Path()
      ..moveTo(3 * s, -8 * s)
      ..cubicTo(-8 * s, -12 * s, -14 * s, -20 * s, -10 * s, -26 * s)
      ..cubicTo(-2 * s, -26 * s, 4 * s, -18 * s, 5 * s, -12 * s)
      ..close();
    final leafPaint1 = Paint()
      ..color = isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A)
      ..style = PaintingStyle.fill;
    canvas.drawPath(leftLeafPath, leafPaint1);

    // Right Leaf (Smaller, fresh green)
    final rightLeafPath = Path()
      ..moveTo(8 * s, -15 * s)
      ..cubicTo(16 * s, -18 * s, 22 * s, -24 * s, 20 * s, -28 * s)
      ..cubicTo(14 * s, -29 * s, 9 * s, -24 * s, 9 * s, -18 * s)
      ..close();
    final leafPaint2 = Paint()
      ..color = isDark ? const Color(0xFF86EFAC) : const Color(0xFF4ADE80)
      ..style = PaintingStyle.fill;
    canvas.drawPath(rightLeafPath, leafPaint2);

    canvas.restore();

    // -------------------------------------------------------------------------
    // 3. Subtle NPR Coin / Accounting Symbol (Bottom Right)
    // -------------------------------------------------------------------------
    final coinCenter = Offset(
      ledgerLeft + ledgerWidth - 4 * s,
      ledgerTop + ledgerHeight - 4 * s,
    );
    final coinRadius = 16.0 * s;

    // Coin Drop Shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.45 : 0.20)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * s);
    canvas.drawCircle(
      coinCenter.translate(1.5 * s, 2 * s),
      coinRadius,
      shadowPaint,
    );

    // Outer Golden Ring
    final coinOuterPaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(coinCenter, coinRadius, coinOuterPaint);

    // Inner Coin Face
    final coinInnerPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(coinCenter, coinRadius - 2 * s, coinInnerPaint);

    // Coin Shimmer / Gleam Effect
    final shimmerOffset = (animationProgress * 3.0 - 1.0) * coinRadius;
    final shimmerPaint = Paint()
      ..shader =
          LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: 0.45),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(
            Rect.fromCircle(
              center: coinCenter.translate(
                shimmerOffset * 0.4,
                shimmerOffset * 0.4,
              ),
              radius: coinRadius,
            ),
          );
    canvas.drawCircle(coinCenter, coinRadius - 2 * s, shimmerPaint);

    // Coin Border
    final coinBorderPaint = Paint()
      ..color = const Color(0xFFB45309)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0 * s;
    canvas.drawCircle(coinCenter, coinRadius, coinBorderPaint);

    // Embossed NPR Currency Sign "रू"
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'रू',
        style: TextStyle(
          color: const Color(0xFF78350F),
          fontSize: 13 * s,
          fontWeight: FontWeight.w900,
          fontFamily: 'sans-serif',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(
        coinCenter.dx - textPainter.width / 2,
        coinCenter.dy - textPainter.height / 2 - 0.5 * s,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _BrandedLogoPainter oldDelegate) {
    return oldDelegate.animationProgress != animationProgress ||
        oldDelegate.isDark != isDark;
  }
}
