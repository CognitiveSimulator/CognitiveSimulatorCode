import 'dart:math' as math;
import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF051A23);
  static const bg2 = Color(0xFF082A36);
  static const bgOuter = Color(0xFF020C13);
  static const card = Color(0xFF0C3140);
  static const card2 = Color(0xFF124354);
  static const line = Color(0xFF2B5361);
  static const line2 = Color(0xFF816841);
  static const tx = Color(0xFFFFF6E6);
  static const mut = Color(0xFFBBD0D3);
  static const mut2 = Color(0xFF91AEB5);

  static const cy = Color(0xFFFFD77D);
  static const cy2 = Color(0xFFFFEAC0);
  static const bl = Color(0xFF85CDDC);
  static const gold = Color(0xFFFFB526);
  static const ok = Color(0xFF2ECC71);
  static const bad = Color(0xFFFC7382);
  static const pur = Color(0xFFF3C397);
  static const pink = Color(0xFFF39DAC);

  static const wine = Color(0xFF741D3A);
  static const crimson = Color(0xFFB20E29);
  static const teal = Color(0xff75eee3);
  static const enamel = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xffffa899),
      Color(0xffdc1031),
      Color(0xff95001c),
      Color(0xff580310),
      Color(0xffb21b2f)
    ],
    stops: [0, .13, .54, .91, 1],
  );
  static final tapPad = BoxDecoration(
    gradient: enamel,
    border: Border.all(color: cy, width: 2),
    borderRadius: BorderRadius.circular(32),
    boxShadow: const [
      BoxShadow(color: Color(0xff500917), offset: Offset(0, 5))
    ],
  );
  static const panel = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xff07535e), Color(0xff003743), Color(0xff002731)],
  );
  static const keyFace = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xff11727a), Color(0xff064654), Color(0xff002b38)],
    stops: [0, .2, 1],
  );
  static BoxDecoration inset({double radius = 13, bool selected = false}) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: selected ? keyFace : panel,
        border: Border.all(color: selected ? cy : const Color(0x6646bcbb)),
      );

  /// Distinct signature color for each cognitive domain + Skill Games.
  static Color forDomain(String? dimId, {bool isSkill = false}) {
    if (isSkill) return gold;
    switch (dimId) {
      case 'speed':
        return cy;
      case 'precision':
        return bad;
      case 'memory':
        return pur;
      case 'attention':
        return gold;
      case 'perception':
        return cy2;
      case 'spatial':
        return bl;
      default:
        return cy;
    }
  }

  static const LinearGradient cyanGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF1CA), Color(0xFFEAC786), Color(0xFFC58A44)],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient blueGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFDC7A1), Color(0xFFFFA951), Color(0xFFC35B1F)],
  );

  static const LinearGradient goldGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE58F), Color(0xFFFFAA45), Color(0xFFD96B16)],
  );

  static const LinearGradient dangerGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFB83C58), crimson, wine],
  );

  static const LinearGradient ghostGrad = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF144357), Color(0xFF082433)],
  );
}

void paintHighlightRing(
    Canvas canvas, Offset center, double radius, Color ink) {
  final ring = Paint()
    ..style = PaintingStyle.stroke
    ..color = ink.withValues(alpha: .65);
  canvas.drawCircle(center, radius, ring..strokeWidth = 1.25);
  canvas.drawArc(Rect.fromCircle(center: center, radius: radius * .94), -2.7,
      1.4, false, ring..strokeCap = StrokeCap.round);
}

Duration uiDuration(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);

class AppTypography {
  static const String fontFamily = 'Roboto';

  static const TextStyle eyebrow = TextStyle(
    fontFamily: fontFamily,
    fontSize: 9,
    fontWeight: FontWeight.w800,
    letterSpacing: 2.6,
    color: AppColors.cy,
  );

  static const TextStyle navTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.8,
    color: AppColors.tx,
  );

  static const TextStyle monoHero = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w900,
    color: AppColors.cy2,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle monoLive = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w900,
    color: AppColors.cy2,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle note = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.45,
    fontWeight: FontWeight.w500,
    color: AppColors.mut,
  );
}

enum NeonButtonVariant { primary, ghost, blue, danger }

class NeonButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final NeonButtonVariant variant;
  final bool small;
  final bool block;
  final double? minHeight;

  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = NeonButtonVariant.primary,
    this.small = false,
    this.block = false,
    this.minHeight,
  });

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    final height = widget.minHeight ?? (widget.small ? 44.0 : 48.0);
    final radius = widget.small ? 12.0 : 14.0;

    Gradient grad;
    Color textColor;
    Color shadowColor;
    Color glowColor;
    Border? border;

    switch (widget.variant) {
      case NeonButtonVariant.primary:
        grad = AppColors.enamel;
        textColor = AppColors.tx;
        shadowColor = const Color(0xff500917);
        glowColor = Colors.transparent;
        border = Border.all(color: AppColors.cy, width: 1.5);
        break;
      case NeonButtonVariant.blue:
        grad = AppColors.blueGrad;
        textColor = const Color(0xFF061633);
        shadowColor = const Color(0xFF803715);
        glowColor = AppColors.bl.withValues(alpha: 0.28);
        break;
      case NeonButtonVariant.danger:
        grad = AppColors.dangerGrad;
        textColor = AppColors.tx;
        shadowColor = const Color(0xFF8A131E);
        glowColor = AppColors.bad.withValues(alpha: 0.28);
        break;
      case NeonButtonVariant.ghost:
        grad = AppColors.keyFace;
        textColor = AppColors.tx;
        shadowColor = const Color(0xFF02111B);
        glowColor = Colors.transparent;
        border = Border.all(color: const Color(0x994ed9d3));
        break;
    }

    return Opacity(
      opacity: disabled ? 0.42 : 1.0,
      child: GestureDetector(
        onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
        onTapUp: disabled
            ? null
            : (_) {
                setState(() => _pressed = false);
                widget.onPressed?.call();
              },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedContainer(
          duration: uiDuration(context, 90),
          transform: Matrix4.translationValues(0, _pressed ? 2.5 : 0, 0),
          width: widget.block ? double.infinity : null,
          constraints: BoxConstraints(minHeight: height),
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 11 : 12),
          decoration: BoxDecoration(
            gradient: grad,
            borderRadius: BorderRadius.circular(radius),
            border: border,
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                offset: Offset(0, _pressed ? 1 : 3.5),
                blurRadius: 0,
              ),
              if (glowColor != Colors.transparent)
                BoxShadow(
                  color: glowColor,
                  offset: const Offset(0, 8),
                  blurRadius: 20,
                ),
            ],
          ),
          alignment: Alignment.center,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: widget.small ? 11.5 : 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .85,
                  color: textColor,
                ),
              )),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final bool round;
  final bool borderless;
  final String? tooltip;

  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.round = false,
    this.borderless = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final child = Opacity(
      opacity: onPressed == null ? 0.35 : 1.0,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(round ? 22 : 12),
          child: Container(
            width: 44,
            height: 44,
            decoration: borderless
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(round ? 22 : 12),
                    border:
                        Border.all(color: AppColors.cy.withValues(alpha: 0.36)),
                    gradient: AppColors.keyFace,
                  ),
            alignment: Alignment.center,
            child: icon,
          ),
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: child) : child;
  }
}

class AmbientBackdrop extends StatelessWidget {
  const AmbientBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: const BoxDecoration(
          gradient: RadialGradient(
              center: Alignment(0, -.32),
              radius: 1.18,
              colors: [Color(0xff006879), Color(0xff003943), Color(0xff001720)],
              stops: [0, .52, 1])),
      child: child);
}

class GoldFrame extends StatelessWidget {
  const GoldFrame(
      {super.key, required this.child, this.radius = 22, this.red = false});
  final Widget child;
  final double radius;
  final bool red;
  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xfffff8cd),
                Color(0xffdf8617),
                Color(0xffffeda4),
                Color(0xff9a5006),
                Color(0xffffd369),
                Color(0xfffff6ce)
              ]),
          boxShadow: const [
            BoxShadow(
                color: Colors.black54, offset: Offset(0, 5), blurRadius: 10)
          ]),
      child: Padding(
          padding: const EdgeInsets.all(2),
          child: DecoratedBox(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius - 2),
                  border: Border.all(color: Colors.black54, width: 1.5),
                  gradient: red
                      ? AppColors.enamel
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                              Color(0xff005965),
                              Color(0xff003039),
                              Color(0xff001e26)
                            ])),
              child: child)));
}

/// Crisp custom-drawn vector icons for all 16 games + system badges.
class AppVectorIcon extends StatelessWidget {
  final String iconKey;
  final Color color;
  final double size;

  const AppVectorIcon({
    super.key,
    required this.iconKey,
    required this.color,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _VectorIconPainter(iconKey: iconKey, color: color),
    );
  }
}

class _VectorIconPainter extends CustomPainter {
  final String iconKey;
  final Color color;

  _VectorIconPainter({required this.iconKey, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (iconKey) {
      case 'bolt':
        final path = Path()
          ..moveTo(13, 2)
          ..lineTo(5, 14)
          ..lineTo(12, 14)
          ..lineTo(11, 22)
          ..lineTo(19, 10)
          ..lineTo(12, 10)
          ..close();
        canvas.drawPath(path, p);
        break;
      case 'target':
        canvas.drawCircle(const Offset(12, 12), 9, p);
        canvas.drawCircle(const Offset(12, 12), 5, p);
        canvas.drawCircle(const Offset(12, 12), 1.8, fill);
        break;
      case 'grid':
        for (int r = 0; r < 3; r++) {
          for (int c = 0; c < 3; c++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(4 + c * 6, 4 + r * 6, 4, 4),
                const Radius.circular(1.2),
              ),
              (r == 1 && c == 1) ? fill : p,
            );
          }
        }
        break;
      case 'hash':
        canvas.drawLine(const Offset(9, 4), const Offset(7, 20), p);
        canvas.drawLine(const Offset(17, 4), const Offset(15, 20), p);
        canvas.drawLine(const Offset(4, 9), const Offset(20, 9), p);
        canvas.drawLine(const Offset(3, 15), const Offset(19, 15), p);
        break;
      case 'orbit':
        canvas.drawCircle(const Offset(12, 12), 3, fill);
        canvas.drawOval(
            Rect.fromCenter(center: const Offset(12, 12), width: 19, height: 8),
            p);
        canvas.drawCircle(const Offset(19, 6), 2, fill);
        break;
      case 'stroop':
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(3, 4, 18, 16), const Radius.circular(4)),
            p);
        canvas.drawLine(const Offset(7, 10), const Offset(17, 10), p);
        canvas.drawLine(const Offset(12, 10), const Offset(12, 17), p);
        break;
      case 'clock':
        canvas.drawCircle(const Offset(12, 12), 9, p);
        canvas.drawLine(const Offset(12, 7), const Offset(12, 12), p);
        canvas.drawLine(const Offset(12, 12), const Offset(16, 14), p);
        break;
      case 'cube':
        final hex = Path()
          ..moveTo(12, 3)
          ..lineTo(20, 7.5)
          ..lineTo(20, 16.5)
          ..lineTo(12, 21)
          ..lineTo(4, 16.5)
          ..lineTo(4, 7.5)
          ..close();
        canvas.drawPath(hex, p);
        canvas.drawLine(const Offset(12, 12), const Offset(12, 21), p);
        canvas.drawLine(const Offset(12, 12), const Offset(20, 7.5), p);
        canvas.drawLine(const Offset(12, 12), const Offset(4, 7.5), p);
        break;
      case 'eye':
        final eye = Path()
          ..moveTo(2.5, 12)
          ..quadraticBezierTo(12, 4, 21.5, 12)
          ..quadraticBezierTo(12, 20, 2.5, 12);
        canvas.drawPath(eye, p);
        canvas.drawCircle(const Offset(12, 12), 3, p);
        break;
      case 'scan':
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(4, 4, 16, 16), const Radius.circular(2.5)),
            p);
        canvas.drawLine(const Offset(12, 4), const Offset(12, 20), p);
        canvas.drawLine(const Offset(4, 12), const Offset(20, 12), p);
        break;
      case 'sped':
        canvas.drawArc(
            const Rect.fromLTWH(3, 5, 18, 18), math.pi, math.pi, false, p);
        canvas.drawLine(const Offset(12, 15), const Offset(17, 10), p);
        canvas.drawCircle(const Offset(12, 15), 1.8, fill);
        break;
      case 'tap':
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(3, 13, 18, 6), const Radius.circular(3)),
            p);
        canvas.drawLine(const Offset(12, 4), const Offset(12, 10), p);
        canvas.drawLine(const Offset(9, 7), const Offset(12, 10), p);
        canvas.drawLine(const Offset(15, 7), const Offset(12, 10), p);
        break;
      case 'key':
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(3, 6, 18, 12), const Radius.circular(3)),
            p);
        for (double x = 7; x <= 17; x += 3.3) {
          canvas.drawCircle(Offset(x, 10), 0.9, fill);
        }
        canvas.drawLine(const Offset(7, 14.5), const Offset(17, 14.5), p);
        break;
      case 'pin':
        canvas.drawCircle(const Offset(12, 9), 4.5, p);
        canvas.drawLine(const Offset(12, 13.5), const Offset(12, 20), p);
        canvas.drawCircle(const Offset(12, 20.5), 1.8, fill);
        break;
      case 'dino':
        // Sleek T-Rex silhouette icon (no plain rectangle)
        final d = Path()
          ..moveTo(5, 17)
          ..lineTo(8, 14)
          ..lineTo(9, 10)
          ..quadraticBezierTo(11, 5, 15, 5)
          ..lineTo(19, 5)
          ..lineTo(19, 8.5)
          ..lineTo(15.5, 9)
          ..lineTo(15, 13)
          ..lineTo(17, 13)
          ..moveTo(11, 14)
          ..lineTo(10, 19)
          ..moveTo(14, 14)
          ..lineTo(15, 19);
        canvas.drawPath(d, p);
        canvas.drawCircle(const Offset(16, 6.8), 0.9, fill);
        break;
      case 'lock':
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(5, 10, 14, 10), const Radius.circular(2.5)),
            p);
        canvas.drawArc(
            const Rect.fromLTWH(8, 5, 8, 10), math.pi, math.pi, false, p);
        break;
      default:
        canvas.drawCircle(const Offset(12, 12), 7, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VectorIconPainter old) =>
      old.iconKey != iconKey || old.color != color;
}

class PressFeedback extends StatefulWidget {
  final Widget child;
  final bool disabled;
  const PressFeedback({super.key, required this.child, this.disabled = false});
  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool down = false;
  void release(PointerEvent _) => setState(() => down = false);
  @override
  Widget build(BuildContext context) => widget.disabled
      ? widget.child
      : Listener(
          onPointerDown: (_) => setState(() => down = true),
          onPointerUp: release,
          onPointerCancel: release,
          child: AnimatedScale(
              scale: down ? 0.965 : 1,
              duration: Duration(milliseconds: down ? 80 : 180),
              curve: down ? Curves.easeOut : Curves.easeOutBack,
              child: widget.child));
}
