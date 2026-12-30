import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'game_icons.dart';

/// Animated 2d6 pair that tumbles, arcs across the board surface, bounces,
/// and cycles intermediate faces before snapping onto the deterministic roll.
/// Can also act directly as the tap-to-roll trigger.
class AnimatedDicePair extends StatefulWidget {
  final int? die1;
  final int? die2;
  final int rollTick;
  final double dieSize;
  final bool showOutcomeBadge;
  final bool canRoll;
  final String? rollPrompt;
  final bool roamBoard;
  final VoidCallback? onTap;

  const AnimatedDicePair({
    super.key,
    required this.die1,
    required this.die2,
    required this.rollTick,
    this.dieSize = 38,
    this.showOutcomeBadge = true,
    this.canRoll = false,
    this.rollPrompt,
    this.roamBoard = false,
    this.onTap,
  });

  @override
  State<AnimatedDicePair> createState() => _AnimatedDicePairState();
}

class _AnimatedDicePairState extends State<AnimatedDicePair>
    with TickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  );
  late final AnimationController _chargeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  bool _charging = false;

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
    _chargeCtrl.dispose();
    super.dispose();
  }

  void _startCharge() {
    if (!widget.canRoll || _ctrl.isAnimating) return;
    setState(() => _charging = true);
    _chargeCtrl.forward(from: 0);
  }

  void _releaseChargeAndRoll() {
    if (!_charging) return;
    setState(() => _charging = false);
    _chargeCtrl.reset();
    if (widget.canRoll) {
      widget.onTap?.call();
    }
  }

  void _cancelCharge() {
    if (!_charging) return;
    setState(() => _charging = false);
    _chargeCtrl.reset();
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
        final rolling = _ctrl.isAnimating && t < 0.84;
        final hopT = (t / 0.84).clamp(0.0, 1.0);
        // Two-bounce envelope: big first arc across the board, smaller second bounce
        final bounceEnv = rolling
            ? (hopT < 0.62
                ? math.sin((hopT / 0.62) * math.pi)
                : 0.42 * math.sin(((hopT - 0.62) / 0.38) * math.pi))
            : 0.0;
        final settleT = ((t - 0.84) / 0.16).clamp(0.0, 1.0);
        final settleScale = rolling
            ? (1.0 + 0.24 * bounceEnv)
            : (1.0 + 0.08 * math.sin(settleT * math.pi));

        final faceStep = rolling ? (t * 12).floor() : 0;
        final shown1 =
            rolling ? ((target1 + faceStep + widget.rollTick) % 6) + 1 : target1;
        final shown2 = rolling
            ? ((target2 + faceStep * 2 + 2 + widget.rollTick) % 6) + 1
            : target2;

        final rot1 = rolling
            ? math.sin(hopT * math.pi * 4) * 0.52 + (hopT * math.pi * 2.5)
            : 0.0;
        final rot2 = rolling
            ? -math.sin(hopT * math.pi * 4) * 0.48 - (hopT * math.pi * 2.5)
            : 0.0;

        // Deterministic scatter direction per rollTick so dice roam freely over the board
        final dir = (widget.rollTick % 2 == 0) ? 1.0 : -1.0;
        final roamEnvelope =
            (rolling && widget.roamBoard) ? math.sin(hopT * math.pi) : 0.0;

        Widget buildDie(
          int value,
          double angle,
          double phaseOffset,
          double roamDx,
          double roamDy,
        ) {
          final localHop = rolling
              ? math.sin(((hopT + phaseOffset).clamp(0.0, 1.0)) * math.pi)
              : 0.0;
          final dy = (rolling ? -localHop * (widget.dieSize * 0.52) : 0.0) +
              roamDy * roamEnvelope;
          final dx = roamDx * roamEnvelope;
          final shadowScale = rolling ? (1.0 - 0.30 * bounceEnv) : 1.0;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(dx, dy),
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
                          color: widget.canRoll && !rolling
                              ? AppColors.harvestGold
                              : (!rolling && isDoubles
                                  ? AppColors.brassGold
                                  : AppColors.soilDark),
                          width: (widget.canRoll || (!rolling && isDoubles))
                              ? 2.4
                              : 1.7,
                        ),
                        boxShadow: [
                          if (widget.canRoll && !rolling)
                            BoxShadow(
                              color:
                                  AppColors.harvestGold.withValues(alpha: 0.65),
                              blurRadius: 12,
                              spreadRadius: 2,
                            )
                          else if (!rolling && isDoubles)
                            BoxShadow(
                              color: AppColors.brassGold.withValues(alpha: 0.58),
                              blurRadius: 10,
                              spreadRadius: 1.5,
                            ),
                          BoxShadow(
                            color: AppColors.soilDark.withValues(alpha: 0.28),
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
                          opacity:
                              (hasRolled || rolling || widget.canRoll) ? 1.0 : 0.5,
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
                Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.scale(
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
                ),
              ],
            ],
          );
        }

        final diceRow = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildDie(
              shown1,
              rot1,
              0.0,
              -widget.dieSize * 2.4 * dir,
              -widget.dieSize * 1.65,
            ),
            SizedBox(width: widget.dieSize * 0.24),
            buildDie(
              shown2,
              rot2,
              0.08,
              widget.dieSize * 2.6 * dir,
              widget.dieSize * 1.15,
            ),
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

        final content = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            diceRow,
            if (widget.canRoll && !rolling) ...[
              const SizedBox(height: 6),
              if (_charging)
                AnimatedBuilder(
                  animation: _chargeCtrl,
                  builder: (context, _) => SizedBox(
                    width: widget.dieSize * 2.4,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: _chargeCtrl.value.clamp(0.08, 1.0),
                        minHeight: 6,
                        backgroundColor:
                            AppColors.parchmentBorder.withValues(alpha: 0.45),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.harvestGold,
                        ),
                      ),
                    ),
                  ),
                ),
              if (_charging) const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: _charging ? AppColors.harvestGold : AppColors.leafGreen,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.soilDark.withValues(alpha: 0.22),
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Text(
                  _charging
                      ? 'Charging roll...'
                      : (widget.rollPrompt ?? 'Tap dice to roll'),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ],
        );

        if (widget.onTap == null) return content;
        return MouseRegion(
          cursor: widget.canRoll
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: widget.canRoll ? (_) => _startCharge() : null,
            onTapUp: widget.canRoll ? (_) => _releaseChargeAndRoll() : null,
            onTapCancel: _cancelCharge,
            child: content,
          ),
        );
      },
    );
  }
}
