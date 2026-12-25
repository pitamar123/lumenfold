import 'package:flutter/material.dart';
import '../../../app/theme.dart';

/// Bespoke faceted quartz crystal icon matching the optical bench crystal geometry,
/// replacing stock Material diamond icons across Victory, Atlas, and HUD telemetry.
class QuartzFacetIcon extends StatelessWidget {
  const QuartzFacetIcon({
    super.key,
    required this.size,
    required this.lit,
    this.color = LumenColors.cyan,
    this.unlitColor = LumenColors.borderGlow,
    this.glow = false,
  });

  final double size;
  final bool lit;
  final Color color;
  final Color unlitColor;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _QuartzFacetPainter(
        lit: lit,
        color: color,
        unlitColor: unlitColor,
        glow: glow,
      ),
    );
  }
}

class _QuartzFacetPainter extends CustomPainter {
  const _QuartzFacetPainter({
    required this.lit,
    required this.color,
    required this.unlitColor,
    required this.glow,
  });

  final bool lit;
  final Color color;
  final Color unlitColor;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.5, size.height * 0.5);
    final r = size.shortestSide * 0.44;

    if (lit && glow) {
      canvas.drawCircle(
        c,
        r * 1.35,
        Paint()
          ..color = color.withValues(alpha: 0.34)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0),
      );
    }

    final diamond = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r * 0.78, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r * 0.78, c.dy)
      ..close();

    if (lit) {
      canvas.drawPath(diamond, Paint()..color = color.withValues(alpha: 0.85));
      final leftFacet = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r * 0.78, c.dy)
        ..close();
      canvas.drawPath(
        leftFacet,
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
    } else {
      canvas.drawPath(
        diamond,
        Paint()..color = unlitColor.withValues(alpha: 0.14),
      );
    }

    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.shortestSide * 0.085).clamp(1.2, 2.2)
        ..strokeJoin = StrokeJoin.round
        ..color = lit ? Colors.white : unlitColor,
    );

    if (lit) {
      canvas.drawCircle(c, r * 0.28, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _QuartzFacetPainter oldDelegate) {
    return oldDelegate.lit != lit ||
        oldDelegate.color != color ||
        oldDelegate.unlitColor != unlitColor ||
        oldDelegate.glow != glow;
  }
}

/// Signature machined luminous optical glass primary CTA button
/// with refined cyan-cerulean gradient, top 1px specular glass edge, and subtle bloom.
class LuminousGlassButton extends StatelessWidget {
  const LuminousGlassButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.minHeight = 52,
  });

  final VoidCallback onPressed;
  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [LumenColors.ctaStart, LumenColors.ctaEnd],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.42),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: LumenColors.cyan.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: LumenColors.obsidian),
              child: IconTheme(
                data: const IconThemeData(color: LumenColors.obsidian, size: 22),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
