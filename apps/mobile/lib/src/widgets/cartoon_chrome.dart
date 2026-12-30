import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'art_assets.dart';

/// Full-bleed painterly countryside backdrop for the Home screen using the
/// bespoke hero farmstead illustration with a warm sunrise-to-parchment fade.
class HeroCountrysideBackdrop extends StatelessWidget {
  final Widget? child;

  const HeroCountrysideBackdrop({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFD7EEF9),
                Color(0xFFF3EBD3),
                AppColors.cream,
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.15),
          child: FractionallySizedBox(
            widthFactor: 1.0,
            heightFactor: 0.72,
            child: Image.asset(
              GameArtPaths.heroFarmstead,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, _, _) => const CozyFarmBackdrop(),
            ),
          ),
        ),
        // Soft sunrise sky mist at very top & parchment tray fade at bottom
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xAAE2F2FA),
                Color(0x18FFF9EA),
                Color(0x28FFF9EA),
                Color(0xE8F6EED9),
                Color(0xFFF6EED9),
              ],
              stops: [0.0, 0.22, 0.56, 0.80, 1.0],
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}

/// Full-bleed cozy cartoon farm scenery backdrop (sky, clouds, sun, red barn,
/// silo, windmill, rolling hills, golden wheat rows, and dirt farm road).
class CozyFarmBackdrop extends StatelessWidget {
  final Widget? child;

  const CozyFarmBackdrop({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _CozyFarmBackdropPainter(),
      child: child,
    );
  }
}

class _CozyFarmBackdropPainter extends CustomPainter {
  const _CozyFarmBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Morning sky gradient
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFBEE7FA),
          Color(0xFFE7F6DF),
          Color(0xFFF8F2DA),
        ],
        stops: [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // 2. Warm sun + soft halo
    final sunCenter = Offset(w * 0.82, h * 0.14);
    canvas.drawCircle(
      sunCenter,
      w * 0.17,
      Paint()..color = const Color(0xFFFFE58F).withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      sunCenter,
      w * 0.105,
      Paint()..color = const Color(0xFFFFD863).withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      sunCenter,
      w * 0.068,
      Paint()..color = const Color(0xFFFFC93C),
    );

    // 3. Soft scalloped cartoon clouds
    _drawCloud(canvas, Offset(w * 0.18, h * 0.13), w * 0.11);
    _drawCloud(canvas, Offset(w * 0.56, h * 0.09), w * 0.085);
    _drawCloud(canvas, Offset(w * 0.74, h * 0.25), w * 0.075);

    final ink = Paint()
      ..color = AppColors.soilDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // 4. Distant sage ridge
    final farHill = Path()
      ..moveTo(0, h * 0.58)
      ..quadraticBezierTo(w * 0.25, h * 0.49, w * 0.52, h * 0.54)
      ..quadraticBezierTo(w * 0.8, h * 0.59, w, h * 0.51)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(farHill, Paint()..color = const Color(0xFF9CCB82));
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.58)
        ..quadraticBezierTo(w * 0.25, h * 0.49, w * 0.52, h * 0.54)
        ..quadraticBezierTo(w * 0.8, h * 0.59, w, h * 0.51),
      ink..color = AppColors.soilDark.withValues(alpha: 0.25),
    );

    // 5. Right ridge Windmill cartoon tower
    _drawWindmill(canvas, Offset(w * 0.80, h * 0.56), w * 0.13, ink);

    // 6. Midground lush rolling pasture
    final midHill = Path()
      ..moveTo(0, h * 0.62)
      ..quadraticBezierTo(w * 0.34, h * 0.57, w * 0.65, h * 0.62)
      ..quadraticBezierTo(w * 0.88, h * 0.65, w, h * 0.59)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(midHill, Paint()..color = const Color(0xFF72B55E));

    // Golden wheat field patch on right midground
    final wheatPatch = Path()
      ..moveTo(w * 0.54, h * 0.63)
      ..quadraticBezierTo(w * 0.78, h * 0.60, w, h * 0.62)
      ..lineTo(w, h * 0.73)
      ..quadraticBezierTo(w * 0.72, h * 0.71, w * 0.50, h * 0.72)
      ..close();
    canvas.drawPath(wheatPatch, Paint()..color = const Color(0xFFE7B64C));
    // Subtle wheat furrows
    final furrowPaint = Paint()
      ..color = const Color(0xFFC99028)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 1; i <= 3; i++) {
      final dy = h * (0.635 + i * 0.022);
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.55, dy)
          ..quadraticBezierTo(w * 0.78, dy - 5, w, dy - 2),
        furrowPaint,
      );
    }

    // 7. Cozy Red Barn & Grain Silo on left hill
    _drawBarnAndSilo(canvas, Offset(w * 0.23, h * 0.61), w * 0.23);

    // 8. Foreground meadow + winding dirt farm lane
    final frontGrass = Path()
      ..moveTo(0, h * 0.69)
      ..quadraticBezierTo(w * 0.45, h * 0.65, w, h * 0.71)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(frontGrass, Paint()..color = const Color(0xFF539A46));

    // Dirt road curving from barn toward bottom center
    final road = Path()
      ..moveTo(w * 0.22, h * 0.66)
      ..quadraticBezierTo(w * 0.44, h * 0.72, w * 0.38, h * 0.86)
      ..lineTo(w * 0.64, h * 0.86)
      ..quadraticBezierTo(w * 0.56, h * 0.71, w * 0.27, h * 0.66)
      ..close();
    canvas.drawPath(road, Paint()..color = const Color(0xFFE5CFA0));
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.83)
        ..quadraticBezierTo(w * 0.5, h * 0.79, w, h * 0.84)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0xFFF6EED9),
    );

    // 9. Simple wooden fence posts along foreground ridge
    final fenceInk = Paint()
      ..color = const Color(0xFF7B4E28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.04, h * 0.685),
      Offset(w * 0.32, h * 0.665),
      fenceInk,
    );
    for (var i = 0; i < 4; i++) {
      final px = w * (0.06 + i * 0.075);
      final py = h * (0.68 - i * 0.004);
      canvas.drawLine(Offset(px, py - 8), Offset(px, py + 7), fenceInk);
    }
  }

  void _drawCloud(Canvas canvas, Offset center, double r) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.88);
    canvas.drawCircle(center, r * 0.55, p);
    canvas.drawCircle(center.translate(-r * 0.45, r * 0.12), r * 0.42, p);
    canvas.drawCircle(center.translate(r * 0.48, r * 0.14), r * 0.40, p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center.translate(0, r * 0.25),
          width: r * 1.4,
          height: r * 0.46,
        ),
        Radius.circular(r * 0.23),
      ),
      p,
    );
  }

  void _drawWindmill(Canvas canvas, Offset base, double scale, Paint ink) {
    final outline = Paint()
      ..color = AppColors.soilDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round;
    final tower = Path()
      ..moveTo(base.dx - scale * 0.22, base.dy)
      ..lineTo(base.dx - scale * 0.12, base.dy - scale * 0.72)
      ..lineTo(base.dx + scale * 0.12, base.dy - scale * 0.72)
      ..lineTo(base.dx + scale * 0.22, base.dy)
      ..close();
    canvas.drawPath(tower, Paint()..color = const Color(0xFFF6E7CB));
    canvas.drawPath(tower, outline);

    final cap = Path()
      ..moveTo(base.dx - scale * 0.15, base.dy - scale * 0.72)
      ..lineTo(base.dx, base.dy - scale * 0.88)
      ..lineTo(base.dx + scale * 0.15, base.dy - scale * 0.72)
      ..close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFFC55738));
    canvas.drawPath(cap, outline);

    final hub = Offset(base.dx, base.dy - scale * 0.70);
    final blade = Paint()
      ..color = const Color(0xFF7B4E28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final arm = scale * 0.42;
    canvas.drawLine(
      hub.translate(-arm, -arm),
      hub.translate(arm, arm),
      blade,
    );
    canvas.drawLine(
      hub.translate(arm, -arm),
      hub.translate(-arm, arm),
      blade,
    );
    canvas.drawCircle(hub, 3.2, Paint()..color = const Color(0xFFF5C542));
  }

  void _drawBarnAndSilo(Canvas canvas, Offset origin, double w) {
    final outline = Paint()
      ..color = AppColors.soilDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    // Silo next to barn
    final siloRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(origin.dx + w * 0.68, origin.dy - w * 0.56, w * 0.26, w * 0.72),
      topLeft: Radius.circular(w * 0.13),
      topRight: Radius.circular(w * 0.13),
    );
    canvas.drawRRect(siloRect, Paint()..color = const Color(0xFFE7DFCF));
    canvas.drawRRect(siloRect, outline);
    canvas.drawArc(
      Rect.fromLTWH(origin.dx + w * 0.68, origin.dy - w * 0.66, w * 0.26, w * 0.24),
      3.14,
      3.14,
      true,
      Paint()..color = const Color(0xFF94A3B8),
    );

    // Barn walls
    final body = Rect.fromLTWH(origin.dx - w * 0.42, origin.dy - w * 0.34, w * 0.84, w * 0.50);
    canvas.drawRect(body, Paint()..color = const Color(0xFFC84630));
    canvas.drawRect(body, outline);

    // Gambrel barn roof
    final roof = Path()
      ..moveTo(origin.dx - w * 0.48, origin.dy - w * 0.32)
      ..lineTo(origin.dx - w * 0.30, origin.dy - w * 0.60)
      ..lineTo(origin.dx, origin.dy - w * 0.72)
      ..lineTo(origin.dx + w * 0.30, origin.dy - w * 0.60)
      ..lineTo(origin.dx + w * 0.48, origin.dy - w * 0.32)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF6B4226));
    canvas.drawPath(roof, outline);

    // White barn door with X cross
    final door = Rect.fromLTWH(origin.dx - w * 0.17, origin.dy - w * 0.14, w * 0.34, w * 0.30);
    canvas.drawRect(door, Paint()..color = const Color(0xFFFDF8ED));
    canvas.drawRect(door, outline);
    canvas.drawLine(door.topLeft, door.bottomRight, outline);
    canvas.drawLine(door.topRight, door.bottomLeft, outline);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Chunky 3D-beveled cartoon game button with bottom lip shadow and glossy rim.
class TactileGameButton extends StatefulWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Widget? customIcon;
  final VoidCallback? onPressed;
  final Color topColor;
  final Color baseColor;
  final Color lipColor;
  final Color foregroundColor;
  final double minHeight;

  const TactileGameButton({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.customIcon,
    this.onPressed,
    this.topColor = const Color(0xFF56AD58),
    this.baseColor = const Color(0xFF39853E),
    this.lipColor = const Color(0xFF235A28),
    this.foregroundColor = Colors.white,
    this.minHeight = 56,
  });

  const TactileGameButton.amber({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.customIcon,
    this.onPressed,
    this.minHeight = 52,
  })  : topColor = const Color(0xFFF2B63D),
        baseColor = const Color(0xFFD88F1C),
        lipColor = const Color(0xFF965A0A),
        foregroundColor = const Color(0xFF33200D);

  const TactileGameButton.wood({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.customIcon,
    this.onPressed,
    this.minHeight = 48,
  })  : topColor = const Color(0xFF9B6439),
        baseColor = const Color(0xFF7B4B27),
        lipColor = const Color(0xFF4D2D15),
        foregroundColor = Colors.white;

  @override
  State<TactileGameButton> createState() => _TactileGameButtonState();
}

class _TactileGameButtonState extends State<TactileGameButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final lipDepth = (_pressed && enabled) ? 1.5 : 4.5;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          margin: EdgeInsets.only(top: 4.5 - lipDepth),
          constraints: BoxConstraints(minHeight: widget.minHeight),
          decoration: BoxDecoration(
            color: widget.lipColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.soilDark, width: 2),
            boxShadow: [
              BoxShadow(
                color: AppColors.soilDark.withValues(alpha: 0.22),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: EdgeInsets.only(bottom: lipDepth),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [widget.topColor, widget.baseColor],
              ),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.customIcon != null) ...[
                  widget.customIcon!,
                  const SizedBox(width: 10),
                ] else if (widget.icon != null) ...[
                  Icon(widget.icon, color: widget.foregroundColor, size: 22),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: widget.subtitle != null
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.foregroundColor,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                      ),
                      if (widget.subtitle != null)
                        Text(
                          widget.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                widget.foregroundColor.withValues(alpha: 0.85),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Warm wooden signboard crest used for the Home title & setup headers.
class WoodenSignboard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const WoodenSignboard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.woodLip,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.soilDark, width: 2.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.soilDark.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.only(bottom: 5),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.woodLight, AppColors.woodMedium],
          ),
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(alpha: 0.25),
              width: 1.5,
            ),
          ),
        ),
        child: Stack(
          children: [
            const Positioned(top: 0, left: 0, child: _BrassRivet()),
            const Positioned(top: 0, right: 0, child: _BrassRivet()),
            const Positioned(bottom: 0, left: 0, child: _BrassRivet()),
            const Positioned(bottom: 0, right: 0, child: _BrassRivet()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _BrassRivet extends StatelessWidget {
  const _BrassRivet();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: AppColors.brassGold,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.soilDark, width: 1.1),
      ),
    );
  }
}

/// Cozy parchment card with crisp ink border & 3D tabletop bevel lip.
class ParchmentGameCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? fillColor;
  final Color? borderColor;

  const ParchmentGameCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.fillColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFD9CBB1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor ?? AppColors.soilDark.withValues(alpha: 0.65),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.soilDark.withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.only(bottom: 3.5),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: fillColor ?? AppColors.parchment,
          borderRadius: BorderRadius.circular(16),
        ),
        child: child,
      ),
    );
  }
}
