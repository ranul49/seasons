import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'game_icons.dart';

/// Animated 2d6 pair that tumbles, hops, rotates, and cycles intermediate
/// faces before snapping cleanly onto the deterministic roll outcome.
class AnimatedDicePair extends StatefulWidget {
  final int? die1;
  final int? die2;
  final int rollTick;
  final double dieSize;
  final bool showOutcomeBadge;

  const AnimatedDicePair({
    super.key,
    required this.die1,
    required this.die2,
    required this.rollTick,
    this.dieSize = 38,
    this.showOutcomeBadge = true,
  });

  @override
  State<AnimatedDicePair> createState() => _AnimatedDicePairState();
}

class _AnimatedDicePairState extends State<AnimatedDicePair>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didUpdateWidget(covariant AnimatedDicePair oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rollTick != oldWidget.rollTick && widget.rollTick > 0) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target1 = widget.die1 ?? 1;
    final target2 = widget.die2 ?? 1;
    final hasRolled = widget.die1 != null && widget.die2 != null;
    final isDoubles = hasRolled && target1 == target2;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.isAnimating ? _ctrl.value : 1.0;
        final rolling = _ctrl.isAnimating && t < 0.78;
        final hopT = (t / 0.78).clamp(0.0, 1.0);
        final hopHeight = rolling ? math.sin(hopT * math.pi) : 0.0;
        final settleT = ((t - 0.78) / 0.22).clamp(0.0, 1.0);
        final settleScale =
            rolling ? (1.0 + 0.22 * hopHeight) : (1.0 + 0.08 * math.sin(settleT * math.pi));

        final faceStep = rolling ? (t * 10).floor() : 0;
        final shown1 = rolling ? ((target1 + faceStep + widget.rollTick) % 6) + 1 : target1;
        final shown2 = rolling
            ? ((target2 + faceStep * 2 + 2 + widget.rollTick) % 6) + 1
            : target2;

        final rot1 = rolling
            ? math.sin(hopT * math.pi * 4) * 0.45 + (hopT * math.pi * 2)
            : 0.0;
        final rot2 = rolling
            ? -math.sin(hopT * math.pi * 4) * 0.42 - (hopT * math.pi * 2)
            : 0.0;

        Widget buildDie(int value, double angle, double phaseOffset) {
          final dy = rolling
              ? -math.sin(((hopT + phaseOffset).clamp(0.0, 1.0)) * math.pi) *
                  (widget.dieSize * 0.42)
              : 0.0;
          final shadowScale = rolling ? (1.0 - 0.28 * hopHeight) : 1.0;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(0, dy),
                child: Transform.rotate(
                  angle: angle,
                  child: Transform.scale(
                    scale: settleScale,
                    child: Container(
                      width: widget.dieSize,
                      height: widget.dieSize,
                      padding: const EdgeInsets.only(bottom: 2.5),
                      decoration: BoxDecoration(
                        color: !rolling && isDoubles
                            ? const Color(0xFFD97706)
                            : const Color(0xFFCBBBA0),
                        borderRadius:
                            BorderRadius.circular(widget.dieSize * 0.25),
                        border: Border.all(
                          color: !rolling && isDoubles
                              ? AppColors.brassGold
                              : AppColors.soilDark,
                          width: !rolling && isDoubles ? 2.2 : 1.7,
                        ),
                        boxShadow: [
                          if (!rolling && isDoubles)
                            BoxShadow(
                              color: AppColors.brassGold.withValues(alpha: 0.58),
                              blurRadius: 10,
                              spreadRadius: 1.5,
                            ),
                          BoxShadow(
                            color: AppColors.soilDark.withValues(alpha: 0.26),
                            offset: const Offset(0, 3),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Colors.white, Color(0xFFF6EFE0)],
                          ),
                          borderRadius:
                              BorderRadius.circular(widget.dieSize * 0.21),
                          border: Border(
                            top: BorderSide(
                              color: Colors.white.withValues(alpha: 0.9),
                              width: 1.2,
                            ),
                          ),
                        ),
                        child: Opacity(
                          opacity: hasRolled || rolling ? 1.0 : 0.45,
                          child: DiceVectorIcon(
                            value: value,
                            size: widget.dieSize * 0.82,
                            color: !rolling && isDoubles
                                ? const Color(0xFF9A5006)
                                : AppColors.soilDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (rolling) ...[
                const SizedBox(height: 2),
                Transform.scale(
                  scale: shadowScale,
                  child: Container(
                    width: widget.dieSize * 0.72,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.soilDark.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
            ],
          );
        }

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildDie(shown1, rot1, 0.0),
            SizedBox(width: widget.dieSize * 0.22),
            buildDie(shown2, rot2, 0.08),
            if (widget.showOutcomeBadge && hasRolled && !rolling) ...[
              SizedBox(width: widget.dieSize * 0.25),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDoubles ? AppColors.harvestGold : AppColors.parchment,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.soilDark,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.soilDark.withValues(alpha: 0.16),
                      offset: const Offset(0, 1.5),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Text(
                  isDoubles
                      ? '${target1 + target2} • DOUBLES!'
                      : 'Total ${target1 + target2}',
                  style: TextStyle(
                    fontSize: (widget.dieSize * 0.30).clamp(10.5, 13.5),
                    fontWeight: FontWeight.w900,
                    color: isDoubles ? Colors.white : AppColors.soilDark,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
