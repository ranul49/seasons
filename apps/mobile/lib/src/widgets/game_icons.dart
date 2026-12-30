import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

/// Custom vector icon matching the Figma "Seasons" icon family for board tiles.
class GameTileIcon extends StatelessWidget {
  final TileType type;
  final double size;
  final Color color;
  final String? deckId;

  const GameTileIcon({
    super.key,
    required this.type,
    this.size = 20,
    required this.color,
    this.deckId,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GameTileIconPainter(
        type: type,
        color: color,
        deckId: deckId,
      ),
    );
  }
}

/// Custom vector icon for the two Monopoly-style center card stacks.
class CardStackIcon extends StatelessWidget {
  final String deckId;
  final double size;
  final Color color;

  const CardStackIcon({
    super.key,
    required this.deckId,
    this.size = 28,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isGuild = deckId == 'farmersGuild' || deckId == 'landGrant';
    return CustomPaint(
      size: Size.square(size),
      painter: _CardStackPainter(isGuild: isGuild, color: color),
    );
  }
}

/// Custom vector icon for the 3-tier farm upgrade ladder (Soil, Irrigation, Greenhouse).
class UpgradeTierIcon extends StatelessWidget {
  final UpgradeType tier;
  final double size;
  final Color color;

  const UpgradeTierIcon({
    super.key,
    required this.tier,
    this.size = 18,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _UpgradeTierPainter(tier: tier, color: color),
    );
  }
}

/// Custom vector icon for the dice button and live rolled die faces.
class DiceVectorIcon extends StatelessWidget {
  final int? value;
  final double size;
  final Color color;

  const DiceVectorIcon({
    super.key,
    this.value,
    this.size = 20,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DiceVectorPainter(value: value ?? 5, color: color),
    );
  }
}

class _GameTileIconPainter extends CustomPainter {
  final TileType type;
  final Color color;
  final String? deckId;

  const _GameTileIconPainter({
    required this.type,
    required this.color,
    this.deckId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (type) {
      case TileType.farm:
        // farm_barn: barn gable roof + body + hayloft X
        final outer = Path()
          ..moveTo(3 * s, 10.5 * s)
          ..lineTo(7 * s, 5.5 * s)
          ..lineTo(12 * s, 3.5 * s)
          ..lineTo(17 * s, 5.5 * s)
          ..lineTo(21 * s, 10.5 * s)
          ..lineTo(21 * s, 20 * s)
          ..lineTo(3 * s, 20 * s)
          ..close();
        canvas.drawPath(outer, stroke);
        final door = Rect.fromLTWH(8.5 * s, 12.5 * s, 7 * s, 7.5 * s);
        canvas.drawRect(door, stroke);
        canvas.drawLine(Offset(8.5 * s, 12.5 * s), Offset(15.5 * s, 20 * s), stroke);
        canvas.drawLine(Offset(15.5 * s, 12.5 * s), Offset(8.5 * s, 20 * s), stroke);
        canvas.drawRect(Rect.fromLTWH(10.5 * s, 7.5 * s, 3 * s, 2.5 * s), stroke);
        break;

      case TileType.marketStall:
        // market_stall: awning scallops + counter
        final awning = Path()
          ..moveTo(3.5 * s, 9 * s)
          ..lineTo(5 * s, 4.5 * s)
          ..lineTo(19 * s, 4.5 * s)
          ..lineTo(20.5 * s, 9 * s)
          ..close();
        canvas.drawPath(awning, stroke);
        final scallop = Path()
          ..moveTo(3.5 * s, 9 * s)
          ..arcToPoint(Offset(9 * s, 9 * s), radius: Radius.circular(2.75 * s), clockwise: false)
          ..arcToPoint(Offset(14.5 * s, 9 * s), radius: Radius.circular(2.75 * s), clockwise: false)
          ..arcToPoint(Offset(20.5 * s, 9 * s), radius: Radius.circular(3 * s), clockwise: false);
        canvas.drawPath(scallop, stroke);
        canvas.drawLine(Offset(5 * s, 11 * s), Offset(5 * s, 19.5 * s), stroke);
        canvas.drawLine(Offset(19 * s, 11 * s), Offset(19 * s, 19.5 * s), stroke);
        canvas.drawLine(Offset(3.5 * s, 19.5 * s), Offset(20.5 * s, 19.5 * s), stroke);
        canvas.drawRect(Rect.fromLTWH(7.5 * s, 13.5 * s, 9 * s, 6 * s), stroke);
        break;

      case TileType.depot:
        // grain_silo: domed cylinder + horizontal rings + door
        final silo = Path()
          ..moveTo(6.5 * s, 9.5 * s)
          ..arcToPoint(Offset(17.5 * s, 9.5 * s), radius: Radius.circular(5.5 * s))
          ..lineTo(17.5 * s, 20 * s)
          ..lineTo(6.5 * s, 20 * s)
          ..close();
        canvas.drawPath(silo, stroke);
        canvas.drawLine(Offset(6.5 * s, 10 * s), Offset(17.5 * s, 10 * s), stroke);
        canvas.drawLine(Offset(6.5 * s, 13.5 * s), Offset(17.5 * s, 13.5 * s), stroke);
        canvas.drawRect(Rect.fromLTWH(10 * s, 15.5 * s, 4 * s, 4.5 * s), stroke);
        break;

      case TileType.route:
        // freight_route: converging rails + dashed centerline
        canvas.drawLine(Offset(7 * s, 4 * s), Offset(4 * s, 20 * s), stroke);
        canvas.drawLine(Offset(17 * s, 4 * s), Offset(20 * s, 20 * s), stroke);
        canvas.drawLine(Offset(12 * s, 5 * s), Offset(12 * s, 8.5 * s), stroke);
        canvas.drawLine(Offset(12 * s, 11 * s), Offset(12 * s, 14.5 * s), stroke);
        canvas.drawLine(Offset(12 * s, 17 * s), Offset(12 * s, 20 * s), stroke);
        break;

      case TileType.start:
        // harvest_gate: flagpole + waving pennant
        canvas.drawLine(Offset(6 * s, 4 * s), Offset(6 * s, 20 * s), stroke);
        final flag = Path()
          ..moveTo(6 * s, 5 * s)
          ..lineTo(19 * s, 5 * s)
          ..lineTo(16.5 * s, 9 * s)
          ..lineTo(19 * s, 13 * s)
          ..lineTo(6 * s, 13 * s);
        canvas.drawPath(flag, stroke);
        break;

      case TileType.event:
        if (deckId == 'farmersGuild' || deckId == 'landGrant') {
          _drawShield(canvas, s, stroke);
        } else {
          // courier_post: envelope
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(3.5 * s, 5.5 * s, 17 * s, 13 * s),
              Radius.circular(2.5 * s),
            ),
            stroke,
          );
          final flap = Path()
            ..moveTo(4 * s, 6.5 * s)
            ..lineTo(12 * s, 12.5 * s)
            ..lineTo(20 * s, 6.5 * s);
          canvas.drawPath(flap, stroke);
        }
        break;

      case TileType.levy:
        // levy_scale: civic tax building with pediment & columns
        final roof = Path()
          ..moveTo(4 * s, 9 * s)
          ..lineTo(12 * s, 4 * s)
          ..lineTo(20 * s, 9 * s)
          ..close();
        canvas.drawPath(roof, stroke);
        canvas.drawLine(Offset(7 * s, 9 * s), Offset(7 * s, 18.5 * s), stroke);
        canvas.drawLine(Offset(12 * s, 9 * s), Offset(12 * s, 18.5 * s), stroke);
        canvas.drawLine(Offset(17 * s, 9 * s), Offset(17 * s, 18.5 * s), stroke);
        canvas.drawLine(Offset(3.5 * s, 19.5 * s), Offset(20.5 * s, 19.5 * s), stroke);
        break;

      case TileType.customsHold:
      case TileType.goToCustomsHold:
        // customs_hold: padlock
        final shackle = Path()
          ..moveTo(8 * s, 10.5 * s)
          ..lineTo(8 * s, 7.5 * s)
          ..arcToPoint(Offset(16 * s, 7.5 * s), radius: Radius.circular(4 * s))
          ..lineTo(16 * s, 10.5 * s);
        canvas.drawPath(shackle, stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(5 * s, 10.5 * s, 14 * s, 10 * s),
            Radius.circular(2.5 * s),
          ),
          stroke,
        );
        canvas.drawCircle(Offset(12 * s, 15.5 * s), 1.3 * s, Paint()..color = color);
        break;

      case TileType.fallow:
        // fallow_sprout: sprouting seedling over rest earth
        canvas.drawLine(Offset(12 * s, 19.5 * s), Offset(12 * s, 10 * s), stroke);
        final leftLeaf = Path()
          ..moveTo(12 * s, 12.5 * s)
          ..quadraticBezierTo(6.5 * s, 12.5 * s, 5.5 * s, 7 * s)
          ..quadraticBezierTo(11 * s, 7 * s, 12 * s, 12.5 * s);
        final rightLeaf = Path()
          ..moveTo(12 * s, 10.5 * s)
          ..quadraticBezierTo(17.5 * s, 10.5 * s, 18.5 * s, 5 * s)
          ..quadraticBezierTo(13 * s, 5 * s, 12 * s, 10.5 * s);
        canvas.drawPath(leftLeaf, stroke);
        canvas.drawPath(rightLeaf, stroke);
        canvas.drawLine(Offset(7 * s, 19.5 * s), Offset(17 * s, 19.5 * s), stroke);
        break;
    }
  }

  void _drawShield(Canvas canvas, double s, Paint stroke) {
    final shield = Path()
      ..moveTo(12 * s, 3.5 * s)
      ..lineTo(19 * s, 6.2 * s)
      ..lineTo(19 * s, 12 * s)
      ..quadraticBezierTo(19 * s, 17.5 * s, 12 * s, 20.5 * s)
      ..quadraticBezierTo(5 * s, 17.5 * s, 5 * s, 12 * s)
      ..lineTo(5 * s, 6.2 * s)
      ..close();
    canvas.drawPath(shield, stroke);
    canvas.drawLine(Offset(12 * s, 7.5 * s), Offset(12 * s, 16 * s), stroke);
    canvas.drawLine(Offset(12 * s, 11.5 * s), Offset(9.2 * s, 9 * s), stroke);
    canvas.drawLine(Offset(12 * s, 11.5 * s), Offset(14.8 * s, 9 * s), stroke);
  }

  @override
  bool shouldRepaint(covariant _GameTileIconPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.color != color ||
      oldDelegate.deckId != deckId;
}

class _CardStackPainter extends CustomPainter {
  final bool isGuild;
  final Color color;

  const _CardStackPainter({required this.isGuild, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (isGuild) {
      final shield = Path()
        ..moveTo(12 * s, 3.5 * s)
        ..lineTo(19 * s, 6.2 * s)
        ..lineTo(19 * s, 12 * s)
        ..quadraticBezierTo(19 * s, 17.5 * s, 12 * s, 20.5 * s)
        ..quadraticBezierTo(5 * s, 17.5 * s, 5 * s, 12 * s)
        ..lineTo(5 * s, 6.2 * s)
        ..close();
      canvas.drawPath(shield, stroke);
      canvas.drawLine(Offset(12 * s, 7.5 * s), Offset(12 * s, 16.5 * s), stroke);
      canvas.drawLine(Offset(12 * s, 11.5 * s), Offset(9 * s, 9 * s), stroke);
      canvas.drawLine(Offset(12 * s, 11.5 * s), Offset(15 * s, 9 * s), stroke);
      canvas.drawLine(Offset(12 * s, 14 * s), Offset(9.5 * s, 12 * s), stroke);
      canvas.drawLine(Offset(12 * s, 14 * s), Offset(14.5 * s, 12 * s), stroke);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(3.5 * s, 5.5 * s, 17 * s, 13 * s),
          Radius.circular(2.5 * s),
        ),
        stroke,
      );
      final flap = Path()
        ..moveTo(4 * s, 6.5 * s)
        ..lineTo(12 * s, 12.5 * s)
        ..lineTo(20 * s, 6.5 * s);
      canvas.drawPath(flap, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _CardStackPainter oldDelegate) =>
      oldDelegate.isGuild != isGuild || oldDelegate.color != color;
}

class _UpgradeTierPainter extends CustomPainter {
  final UpgradeType tier;
  final Color color;

  const _UpgradeTierPainter({required this.tier, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (tier) {
      case UpgradeType.soil:
        // Rich tilled earth mound + bright twin-leaf sprout
        final mound = Path()
          ..moveTo(3 * s, 19.5 * s)
          ..quadraticBezierTo(12 * s, 13.5 * s, 21 * s, 19.5 * s)
          ..close();
        canvas.drawPath(
          mound,
          Paint()..color = const Color(0xFF9C6644).withValues(alpha: 0.35),
        );
        canvas.drawPath(mound, stroke);
        canvas.drawLine(
          Offset(6 * s, 19.5 * s),
          Offset(18 * s, 19.5 * s),
          stroke,
        );
        canvas.drawLine(
          Offset(12 * s, 16.5 * s),
          Offset(12 * s, 8 * s),
          stroke,
        );
        final rightLeaf = Path()
          ..moveTo(12 * s, 11 * s)
          ..quadraticBezierTo(17.5 * s, 11 * s, 18 * s, 5.5 * s)
          ..quadraticBezierTo(12.5 * s, 5.5 * s, 12 * s, 11 * s);
        final leftLeaf = Path()
          ..moveTo(12 * s, 12.5 * s)
          ..quadraticBezierTo(7.5 * s, 12.5 * s, 7 * s, 8 * s)
          ..quadraticBezierTo(11.5 * s, 8 * s, 12 * s, 12.5 * s);
        final leafFill = Paint()
          ..color = const Color(0xFF4CAF50).withValues(alpha: 0.45);
        canvas.drawPath(rightLeaf, leafFill);
        canvas.drawPath(leftLeaf, leafFill);
        canvas.drawPath(rightLeaf, stroke);
        canvas.drawPath(leftLeaf, stroke);
        break;

      case UpgradeType.irrigation:
        // Sky-blue water droplet + specular highlight + ripple
        final drop = Path()
          ..moveTo(12 * s, 3 * s)
          ..cubicTo(12 * s, 3 * s, 18.2 * s, 10 * s, 18.2 * s, 14 * s)
          ..arcToPoint(
            Offset(5.8 * s, 14 * s),
            radius: Radius.circular(6.2 * s),
          )
          ..cubicTo(5.8 * s, 10 * s, 12 * s, 3 * s, 12 * s, 3 * s)
          ..close();
        canvas.drawPath(
          drop,
          Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.38),
        );
        canvas.drawPath(drop, stroke);
        final shine = Path()
          ..moveTo(9.4 * s, 13.8 * s)
          ..arcToPoint(
            Offset(12 * s, 16.4 * s),
            radius: Radius.circular(2.6 * s),
            clockwise: false,
          );
        canvas.drawPath(shine, stroke);
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(12 * s, 19.6 * s),
            width: 13 * s,
            height: 3.4 * s,
          ),
          0.15,
          2.84,
          false,
          stroke,
        );
        break;

      case UpgradeType.greenhouse:
        // Pitched glasshouse with aqua glass fill, timber frame, and doorway
        final house = Path()
          ..moveTo(3.5 * s, 11 * s)
          ..lineTo(12 * s, 4.2 * s)
          ..lineTo(20.5 * s, 11 * s)
          ..lineTo(20.5 * s, 19.5 * s)
          ..lineTo(3.5 * s, 19.5 * s)
          ..close();
        canvas.drawPath(
          house,
          Paint()..color = const Color(0xFF6EE7B7).withValues(alpha: 0.38),
        );
        canvas.drawPath(house, stroke);
        canvas.drawLine(Offset(12 * s, 4.2 * s), Offset(12 * s, 19.5 * s), stroke);
        canvas.drawLine(Offset(3.5 * s, 12 * s), Offset(20.5 * s, 12 * s), stroke);
        canvas.drawRect(
          Rect.fromLTWH(9.6 * s, 14.5 * s, 4.8 * s, 5 * s),
          Paint()..color = const Color(0xFFFEF3C7).withValues(alpha: 0.7),
        );
        canvas.drawRect(
          Rect.fromLTWH(9.6 * s, 14.5 * s, 4.8 * s, 5 * s),
          stroke,
        );
        break;

      case UpgradeType.conservatory:
        // Grand arched glass conservatory dome + twin wings + gold finial
        final wings = Path()
          ..moveTo(2.8 * s, 12.8 * s)
          ..lineTo(7 * s, 10 * s)
          ..lineTo(7 * s, 19.5 * s)
          ..lineTo(2.8 * s, 19.5 * s)
          ..close()
          ..moveTo(17 * s, 10 * s)
          ..lineTo(21.2 * s, 12.8 * s)
          ..lineTo(21.2 * s, 19.5 * s)
          ..lineTo(17 * s, 19.5 * s)
          ..close();
        final glassFill = Paint()
          ..color = const Color(0xFFFDE68A).withValues(alpha: 0.45);
        canvas.drawPath(wings, glassFill);
        canvas.drawPath(wings, stroke);
        final dome = Path()
          ..moveTo(7 * s, 10 * s)
          ..arcToPoint(Offset(17 * s, 10 * s), radius: Radius.circular(5 * s))
          ..lineTo(17 * s, 19.5 * s)
          ..lineTo(7 * s, 19.5 * s)
          ..close();
        canvas.drawPath(
          dome,
          Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.30),
        );
        canvas.drawPath(dome, stroke);
        canvas.drawLine(Offset(12 * s, 5 * s), Offset(12 * s, 19.5 * s), stroke);
        canvas.drawLine(Offset(7 * s, 12.2 * s), Offset(17 * s, 12.2 * s), stroke);
        canvas.drawCircle(
          Offset(12 * s, 3.2 * s),
          1.3 * s,
          Paint()..color = const Color(0xFFF59E0B),
        );
        canvas.drawRect(
          Rect.fromLTWH(10 * s, 14.5 * s, 4 * s, 5 * s),
          stroke,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _UpgradeTierPainter oldDelegate) =>
      oldDelegate.tier != tier || oldDelegate.color != color;
}

/// Compact row of visual building badges for Track Cards and compact headers.
class FarmBuildingBadges extends StatelessWidget {
  final TileState tileState;

  const FarmBuildingBadges({super.key, required this.tileState});

  @override
  Widget build(BuildContext context) {
    final hasSoil = tileState.upgrades.contains(UpgradeType.soil);
    final hasIrrig = tileState.upgrades.contains(UpgradeType.irrigation);
    final hasConservatory =
        tileState.upgrades.contains(UpgradeType.conservatory);
    final gh = tileState.greenhouseCount > 0
        ? tileState.greenhouseCount
        : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);

    if (!hasSoil && !hasIrrig && !hasConservatory && gh == 0) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 3,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (hasSoil)
          _badgePill(
            bg: const Color(0xFFF2E6D8),
            border: const Color(0xFF8D5524),
            child: const UpgradeTierIcon(
              tier: UpgradeType.soil,
              size: 11,
              color: Color(0xFF5C3A21),
            ),
          ),
        if (hasIrrig)
          _badgePill(
            bg: const Color(0xFFE0F2FE),
            border: const Color(0xFF0284C7),
            child: const UpgradeTierIcon(
              tier: UpgradeType.irrigation,
              size: 11,
              color: Color(0xFF0369A1),
            ),
          ),
        if (hasConservatory)
          _badgePill(
            bg: const Color(0xFFFEF3C7),
            border: const Color(0xFFD97706),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                UpgradeTierIcon(
                  tier: UpgradeType.conservatory,
                  size: 11.5,
                  color: Color(0xFF92400E),
                ),
                SizedBox(width: 2),
                Text(
                  'EC',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF92400E),
                  ),
                ),
              ],
            ),
          )
        else if (gh > 0)
          _badgePill(
            bg: const Color(0xFFD1FAE5),
            border: const Color(0xFF059669),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < gh.clamp(0, 4); i++)
                  const Padding(
                    padding: EdgeInsets.only(right: 1),
                    child: UpgradeTierIcon(
                      tier: UpgradeType.greenhouse,
                      size: 10.5,
                      color: Color(0xFF065F46),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _badgePill({
    required Color bg,
    required Color border,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border.withValues(alpha: 0.6), width: 0.9),
      ),
      child: child,
    );
  }
}

/// Visual farm development stage banner for FarmScreen and PropertyDeedCard.
class FarmStageBanner extends StatelessWidget {
  final TileState tileState;
  final int maxGreenhouses;

  const FarmStageBanner({
    super.key,
    required this.tileState,
    this.maxGreenhouses = 4,
  });

  @override
  Widget build(BuildContext context) {
    final hasSoil = tileState.upgrades.contains(UpgradeType.soil);
    final hasIrrig = tileState.upgrades.contains(UpgradeType.irrigation);
    final hasConservatory =
        tileState.upgrades.contains(UpgradeType.conservatory);
    final gh = tileState.greenhouseCount > 0
        ? tileState.greenhouseCount
        : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);

    final stage = hasConservatory
        ? 3 + maxGreenhouses
        : (gh > 0
            ? 2 + gh
            : (hasIrrig ? 2 : (hasSoil ? 1 : 0)));
    final maxStage = 3 + maxGreenhouses;

    final String stageTitle;
    if (hasConservatory) {
      stageTitle = 'Export Conservatory';
    } else if (gh > 0) {
      stageTitle = '$gh ${gh == 1 ? 'Greenhouse' : 'Greenhouses'}';
    } else if (hasIrrig) {
      stageTitle = 'Irrigated Plot';
    } else if (hasSoil) {
      stageTitle = 'Tilled Soil';
    } else {
      stageTitle = 'Open Pasture';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: hasConservatory
              ? const [Color(0xFFFEF3C7), Color(0xFFFDE68A)]
              : (gh > 0
                  ? const [Color(0xFFECFDF5), Color(0xFFD1FAE5)]
                  : const [Color(0xFFF8F4EC), Color(0xFFEFE7D6)]),
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasConservatory
              ? const Color(0xFFD97706).withValues(alpha: 0.55)
              : const Color(0xFF5C4033).withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          if (hasConservatory)
            const UpgradeTierIcon(
              tier: UpgradeType.conservatory,
              size: 22,
              color: Color(0xFF92400E),
            )
          else if (gh > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < gh.clamp(0, maxGreenhouses); i++)
                  const Padding(
                    padding: EdgeInsets.only(right: 2),
                    child: UpgradeTierIcon(
                      tier: UpgradeType.greenhouse,
                      size: 18,
                      color: Color(0xFF065F46),
                    ),
                  ),
              ],
            )
          else if (hasIrrig)
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                UpgradeTierIcon(
                  tier: UpgradeType.soil,
                  size: 18,
                  color: Color(0xFF5C3A21),
                ),
                SizedBox(width: 3),
                UpgradeTierIcon(
                  tier: UpgradeType.irrigation,
                  size: 18,
                  color: Color(0xFF0369A1),
                ),
              ],
            )
          else if (hasSoil)
            const UpgradeTierIcon(
              tier: UpgradeType.soil,
              size: 18,
              color: Color(0xFF5C3A21),
            )
          else
            Icon(
              Icons.grass_rounded,
              size: 18,
              color: const Color(0xFF5C4033).withValues(alpha: 0.55),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              stageTitle,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF3E2723),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Stage $stage/$maxStage',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF5C4033),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiceVectorPainter extends CustomPainter {
  final int value;
  final Color color;

  const _DiceVectorPainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3.5 * s, 3.5 * s, 17 * s, 17 * s),
        Radius.circular(4 * s),
      ),
      stroke,
    );

    final pipPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    void pip(double x, double y) {
      canvas.drawCircle(Offset(x * s, y * s), 1.45 * s, pipPaint);
    }

    switch (value.clamp(1, 6)) {
      case 1:
        pip(12, 12);
        break;
      case 2:
        pip(8.2, 8.2);
        pip(15.8, 15.8);
        break;
      case 3:
        pip(8.0, 8.0);
        pip(12, 12);
        pip(16.0, 16.0);
        break;
      case 4:
        pip(8.2, 8.2);
        pip(15.8, 8.2);
        pip(8.2, 15.8);
        pip(15.8, 15.8);
        break;
      case 5:
        pip(8.2, 8.2);
        pip(15.8, 8.2);
        pip(12, 12);
        pip(8.2, 15.8);
        pip(15.8, 15.8);
        break;
      case 6:
        pip(8.2, 7.6);
        pip(15.8, 7.6);
        pip(8.2, 12);
        pip(15.8, 12);
        pip(8.2, 16.4);
        pip(15.8, 16.4);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _DiceVectorPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}

/// Custom farm-object token representing each player on the board & HUD.
class PlayerTokenIcon extends StatelessWidget {
  final PlayerToken token;
  final double size;
  final Color color;

  const PlayerTokenIcon({
    super.key,
    required this.token,
    this.size = 18,
    this.color = const Color(0xFF3E2C1C),
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/tokens/${token.name}.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => CustomPaint(
        size: Size.square(size),
        painter: _PlayerTokenPainter(token: token, color: color),
      ),
    );
  }
}

class _PlayerTokenPainter extends CustomPainter {
  final PlayerToken token;
  final Color color;

  const _PlayerTokenPainter({required this.token, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (token) {
      case PlayerToken.tractor:
        // Large rear wheel, small front wheel, cab, hood, exhaust
        canvas.drawCircle(Offset(7.5 * s, 16.5 * s), 3.6 * s, stroke);
        canvas.drawCircle(Offset(7.5 * s, 16.5 * s), 1.0 * s, fill);
        canvas.drawCircle(Offset(18 * s, 17.6 * s), 2.3 * s, stroke);
        final body = Path()
          ..moveTo(5.5 * s, 13 * s)
          ..lineTo(5.5 * s, 7 * s)
          ..lineTo(11.5 * s, 7 * s)
          ..lineTo(11.5 * s, 11.2 * s)
          ..lineTo(18.8 * s, 11.2 * s)
          ..lineTo(18.8 * s, 15.2 * s)
          ..moveTo(11.2 * s, 16.5 * s)
          ..lineTo(15.5 * s, 16.5 * s);
        canvas.drawPath(body, stroke);
        canvas.drawLine(Offset(16 * s, 11.2 * s), Offset(16 * s, 6.8 * s), stroke);
        break;

      case PlayerToken.sickle:
        // Crescent harvest blade + wooden handle
        final blade = Path()
          ..moveTo(6 * s, 10.5 * s)
          ..cubicTo(7.5 * s, 4 * s, 17.5 * s, 3.5 * s, 19 * s, 11.5 * s)
          ..cubicTo(16.2 * s, 7.5 * s, 10.5 * s, 7.8 * s, 12.2 * s, 13.8 * s)
          ..close();
        canvas.drawPath(blade, stroke);
        canvas.drawLine(Offset(12.2 * s, 13.8 * s), Offset(6 * s, 20 * s), stroke);
        break;

      case PlayerToken.shovel:
        // D-grip handle + shaft + pointed spade blade
        canvas.drawLine(Offset(9 * s, 4 * s), Offset(15 * s, 4 * s), stroke);
        final grip = Path()
          ..moveTo(9.5 * s, 4 * s)
          ..lineTo(9.5 * s, 7 * s)
          ..lineTo(14.5 * s, 7 * s)
          ..lineTo(14.5 * s, 4 * s);
        canvas.drawPath(grip, stroke);
        canvas.drawLine(Offset(12 * s, 7 * s), Offset(12 * s, 13 * s), stroke);
        final blade = Path()
          ..moveTo(7.8 * s, 13 * s)
          ..lineTo(16.2 * s, 13 * s)
          ..lineTo(16.2 * s, 17.2 * s)
          ..lineTo(12 * s, 20.8 * s)
          ..lineTo(7.8 * s, 17.2 * s)
          ..close();
        canvas.drawPath(blade, stroke);
        break;

      case PlayerToken.pitchfork:
        // Handle + crossbar + 3 tines
        canvas.drawLine(Offset(12 * s, 20.5 * s), Offset(12 * s, 3.8 * s), stroke);
        canvas.drawLine(Offset(7 * s, 10.5 * s), Offset(17 * s, 10.5 * s), stroke);
        canvas.drawLine(Offset(7 * s, 10.5 * s), Offset(7 * s, 4.2 * s), stroke);
        canvas.drawLine(Offset(17 * s, 10.5 * s), Offset(17 * s, 4.2 * s), stroke);
        break;

      case PlayerToken.wheelbarrow:
        // Tray, handle, support leg, front wheel
        final tray = Path()
          ..moveTo(6 * s, 9 * s)
          ..lineTo(18 * s, 9 * s)
          ..lineTo(15.5 * s, 15.2 * s)
          ..lineTo(8 * s, 15.2 * s)
          ..close();
        canvas.drawPath(tray, stroke);
        canvas.drawLine(Offset(7 * s, 12 * s), Offset(3 * s, 12 * s), stroke);
        canvas.drawLine(Offset(9 * s, 15.2 * s), Offset(7.5 * s, 19.5 * s), stroke);
        canvas.drawLine(Offset(15.5 * s, 15.2 * s), Offset(18.5 * s, 17 * s), stroke);
        canvas.drawCircle(Offset(18.5 * s, 17.2 * s), 2.6 * s, stroke);
        break;

      case PlayerToken.wateringCan:
        // Can body + arched handle + spout with rose head
        canvas.drawRect(Rect.fromLTWH(6.5 * s, 10.5 * s, 9 * s, 9 * s), stroke);
        final handle = Path()
          ..moveTo(7.5 * s, 10.5 * s)
          ..cubicTo(7.5 * s, 5.5 * s, 14.5 * s, 5.5 * s, 14.5 * s, 10.5 * s);
        canvas.drawPath(handle, stroke);
        canvas.drawLine(Offset(15.5 * s, 16.5 * s), Offset(20.5 * s, 10 * s), stroke);
        canvas.drawLine(Offset(19.5 * s, 8.5 * s), Offset(21.5 * s, 11.5 * s), stroke);
        break;

      case PlayerToken.strawHat:
        // Wide brim + rounded crown + ribbon band
        final brim = Path()
          ..moveTo(2.8 * s, 15.2 * s)
          ..quadraticBezierTo(12 * s, 17.2 * s, 21.2 * s, 15.2 * s);
        canvas.drawPath(brim, stroke);
        final crown = Path()
          ..moveTo(7.2 * s, 15.2 * s)
          ..lineTo(8.5 * s, 8 * s)
          ..quadraticBezierTo(12 * s, 6.2 * s, 15.5 * s, 8 * s)
          ..lineTo(16.8 * s, 15.2 * s);
        canvas.drawPath(crown, stroke);
        canvas.drawLine(Offset(7.8 * s, 12.6 * s), Offset(16.2 * s, 12.6 * s), stroke);
        break;

      case PlayerToken.windmill:
        // Tapered tower + 4 diagonal blades
        final tower = Path()
          ..moveTo(8.2 * s, 20 * s)
          ..lineTo(10.2 * s, 10 * s)
          ..lineTo(13.8 * s, 10 * s)
          ..lineTo(15.8 * s, 20 * s)
          ..close();
        canvas.drawPath(tower, stroke);
        canvas.drawLine(Offset(6 * s, 4 * s), Offset(18 * s, 14 * s), stroke);
        canvas.drawLine(Offset(18 * s, 4 * s), Offset(6 * s, 14 * s), stroke);
        canvas.drawCircle(Offset(12 * s, 9 * s), 1.5 * s, fill);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _PlayerTokenPainter oldDelegate) =>
      oldDelegate.token != token || oldDelegate.color != color;
}
