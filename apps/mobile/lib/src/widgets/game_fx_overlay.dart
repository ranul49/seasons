import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../theme.dart';
import 'art_assets.dart';

/// Immutable event descriptor for floating cash and crop popups on the board.
class FloatingPopEvent {
  final int id;
  final String text;
  final Color color;
  final IconData icon;

  const FloatingPopEvent({
    required this.id,
    required this.text,
    required this.color,
    required this.icon,
  });
}

/// Damped horizontal shake container triggered briefly on weather disasters.
class DisasterShakeWrapper extends StatefulWidget {
  final int shakeTick;
  final Widget child;

  const DisasterShakeWrapper({
    super.key,
    required this.shakeTick,
    required this.child,
  });

  @override
  State<DisasterShakeWrapper> createState() => _DisasterShakeWrapperState();
}

class _DisasterShakeWrapperState extends State<DisasterShakeWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void didUpdateWidget(covariant DisasterShakeWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeTick != oldWidget.shakeTick && widget.shakeTick > 0) {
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
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        if (!_ctrl.isAnimating) return child!;
        final decay = 1.0 - _ctrl.value;
        final dx = math.sin(_ctrl.value * math.pi * 7) * 7.5 * decay;
        final dy = math.cos(_ctrl.value * math.pi * 5) * 3.0 * decay;
        return Transform.translate(offset: Offset(dx, dy), child: child);
      },
      child: widget.child,
    );
  }
}

/// Single animated floating popup pill (+$150, +3 Corn, -$40 Toll).
class FloatingPopBadge extends StatefulWidget {
  final FloatingPopEvent event;
  final int laneIndex;

  const FloatingPopBadge({
    super.key,
    required this.event,
    this.laneIndex = 0,
  });

  @override
  State<FloatingPopBadge> createState() => _FloatingPopBadgeState();
}

class _FloatingPopBadgeState extends State<FloatingPopBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        final dy = -52.0 * Curves.easeOut.transform(t);
        final scale = t < 0.18
            ? Curves.easeOutBack.transform((t / 0.18).clamp(0.0, 1.0))
            : 1.0;
        final opacity = t < 0.72 ? 1.0 : ((1.0 - t) / 0.28).clamp(0.0, 1.0);
        final offsetX = ((widget.laneIndex % 3) - 1) * 28.0;

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(offsetX, dy),
            child: Transform.scale(
              scale: scale.clamp(0.2, 1.25),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: widget.event.color,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      offset: const Offset(0, 3),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.event.icon, size: 15, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      widget.event.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Finite seasonal transition celebration banner with falling leaf/petal/snow particles.
class SeasonTransitionOverlay extends StatefulWidget {
  final Season season;
  final int year;
  final int triggerTick;

  const SeasonTransitionOverlay({
    super.key,
    required this.season,
    required this.year,
    required this.triggerTick,
  });

  @override
  State<SeasonTransitionOverlay> createState() =>
      _SeasonTransitionOverlayState();
}

class _SeasonTransitionOverlayState extends State<SeasonTransitionOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1650),
  );

  @override
  void initState() {
    super.initState();
    if (widget.triggerTick > 0) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant SeasonTransitionOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerTick != oldWidget.triggerTick && widget.triggerTick > 0) {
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
    if (widget.triggerTick == 0) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        if (t <= 0 || t >= 1.0) return const SizedBox.shrink();

        final slideIn = Curves.easeOutBack.transform((t / 0.24).clamp(0.0, 1.0));
        final fadeOut = t < 0.78 ? 1.0 : ((1.0 - t) / 0.22).clamp(0.0, 1.0);
        final color = seasonColor(widget.season);

        return IgnorePointer(
          child: Opacity(
            opacity: fadeOut,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SeasonParticlesPainter(
                      progress: t,
                      season: widget.season,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(0, -0.78 + (1 - slideIn) * -0.18),
                  child: Transform.scale(
                    scale: 0.85 + 0.15 * slideIn,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.parchment,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: color, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            offset: const Offset(0, 5),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SeasonArtEmblem(season: widget.season, size: 44),
                          const SizedBox(width: 12),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${seasonLabel(widget.season).toUpperCase()} ARRIVED',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.9,
                                  color: color,
                                ),
                              ),
                              Text(
                                'Year ${widget.year} • ${_seasonSubtitle(widget.season)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.soilDark,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _seasonSubtitle(Season s) => switch (s) {
    Season.planting => 'Time to sow fresh crops',
    Season.growing => 'Fields soak up warm rain',
    Season.harvest => 'Oversupply nudges prices down',
    Season.offSeason => 'Prices rebound in cold storage',
  };
}

/// Finite animated storm overlay (rain streaks + lightning flash) for disasters.
class WeatherDisasterOverlay extends StatefulWidget {
  final int triggerTick;

  const WeatherDisasterOverlay({
    super.key,
    required this.triggerTick,
  });

  @override
  State<WeatherDisasterOverlay> createState() => _WeatherDisasterOverlayState();
}

class _WeatherDisasterOverlayState extends State<WeatherDisasterOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );

  @override
  void initState() {
    super.initState();
    if (widget.triggerTick > 0) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant WeatherDisasterOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerTick != oldWidget.triggerTick && widget.triggerTick > 0) {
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
    if (widget.triggerTick == 0) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        if (t <= 0 || t >= 1.0) return const SizedBox.shrink();
        final flash = (t < 0.16)
            ? math.sin((t / 0.16) * math.pi) * 0.38
            : (t > 0.32 && t < 0.44)
                ? math.sin(((t - 0.32) / 0.12) * math.pi) * 0.24
                : 0.0;
        final fade = t < 0.72 ? 1.0 : ((1.0 - t) / 0.28).clamp(0.0, 1.0);
        return IgnorePointer(
          child: Opacity(
            opacity: fade,
            child: Stack(
              children: [
                if (flash > 0)
                  Positioned.fill(
                    child: Container(
                      color: const Color(0xFFFFF2B2).withValues(alpha: flash),
                    ),
                  ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StormRainPainter(progress: t),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SeasonParticlesPainter extends CustomPainter {
  final double progress;
  final Season season;

  const _SeasonParticlesPainter({required this.progress, required this.season});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final baseColor = switch (season) {
      Season.planting => const Color(0xFF86EFAC),
      Season.growing => const Color(0xFFFDE047),
      Season.harvest => const Color(0xFFF97316),
      Season.offSeason => Colors.white,
    };

    for (var i = 0; i < 20; i++) {
      final seed = (i * 73 + 19) % 100 / 100.0;
      final speed = 0.7 + (i % 5) * 0.14;
      final y = ((progress * speed + seed * 0.35) % 1.05) * size.height;
      final sway = math.sin(progress * math.pi * 4 + i) * 16;
      final x = (seed * size.width) + sway;
      paint.color = baseColor.withValues(alpha: 0.85);

      if (season == Season.offSeason || season == Season.growing) {
        canvas.drawCircle(Offset(x, y), 3.2 + (i % 3), paint);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(progress * math.pi * 2 + i);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 9, height: 5),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SeasonParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.season != season;
}

class _StormRainPainter extends CustomPainter {
  final double progress;

  const _StormRainPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final rainPaint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.55)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 28; i++) {
      final rx = ((i * 53 + 17) % 100) / 100.0 * size.width;
      final ryStart = (((i * 29) % 100) / 100.0 + progress * 2.1) % 1.1;
      final y = ryStart * size.height;
      canvas.drawLine(
        Offset(rx, y),
        Offset(rx - 10, y + 22),
        rainPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StormRainPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Finite radial celebration burst (confetti coins, leaves & stars) for buys,
/// doubles, harvests, and completed color sets.
class CelebrationBurstOverlay extends StatefulWidget {
  final int triggerTick;
  final Color accentColor;
  final String? label;

  const CelebrationBurstOverlay({
    super.key,
    required this.triggerTick,
    this.accentColor = AppColors.brassGold,
    this.label,
  });

  @override
  State<CelebrationBurstOverlay> createState() =>
      _CelebrationBurstOverlayState();
}

class _CelebrationBurstOverlayState extends State<CelebrationBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  @override
  void initState() {
    super.initState();
    if (widget.triggerTick > 0) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant CelebrationBurstOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerTick != oldWidget.triggerTick && widget.triggerTick > 0) {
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
    if (widget.triggerTick == 0) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        if (t <= 0 || t >= 1.0) return const SizedBox.shrink();
        final opacity = t < 0.72 ? 1.0 : ((1.0 - t) / 0.28).clamp(0.0, 1.0);
        return IgnorePointer(
          child: Opacity(
            opacity: opacity,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CelebrationBurstPainter(
                      progress: t,
                      accentColor: widget.accentColor,
                    ),
                  ),
                ),
                if (widget.label != null && widget.label!.isNotEmpty)
                  Align(
                    alignment: Alignment(0, -0.15 - t * 0.14),
                    child: Transform.scale(
                      scale: Curves.easeOutBack
                          .transform((t / 0.25).clamp(0.0, 1.0)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: widget.accentColor,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          widget.label!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CelebrationBurstPainter extends CustomPainter {
  final double progress;
  final Color accentColor;

  const _CelebrationBurstPainter({
    required this.progress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.42);
    final ease = Curves.easeOutCubic.transform(progress);
    final palette = [
      accentColor,
      AppColors.brassGold,
      AppColors.leafGreen,
      AppColors.harvestGold,
      Colors.white,
    ];
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < 24; i++) {
      final angle = (i / 24.0) * math.pi * 2 + (i % 3) * 0.14;
      final dist = (48.0 + (i % 4) * 34.0) * ease;
      final gravity = progress * progress * 44.0;
      final x = center.dx + math.cos(angle) * dist;
      final y = center.dy + math.sin(angle) * dist + gravity;
      paint.color = palette[i % palette.length];

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * math.pi * 3 + i);
      if (i % 2 == 0) {
        canvas.drawCircle(Offset.zero, 4.2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 9, height: 5),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accentColor != accentColor;
}
