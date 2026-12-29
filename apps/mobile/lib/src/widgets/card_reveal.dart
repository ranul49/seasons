import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'art_assets.dart';
import 'cartoon_chrome.dart';
import 'game_icons.dart';

/// Shows an animated 3D flip reveal dialog for a drawn Event or Disaster card.
Future<void> showCardDrawDialog(
  BuildContext context,
  DrawnCardRecord card,
) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss card',
    barrierColor: Colors.black.withValues(alpha: 0.56),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, _) => _AnimatedCardRevealDialog(card: card),
  );
}

/// Interactive deck browser showing remaining/discarded counts, recent draws,
/// and all cards styled as board-game mini cards.
Future<void> showDeckInspectorDialog(
  BuildContext context,
  GameController ctrl,
  String deckId,
) {
  final title = ctrl.deckDisplayName(deckId);
  final remaining = ctrl.deckRemainingCount(deckId);
  final discardCount = (ctrl.state.eventDiscards[deckId] ?? const []).length;
  final cards = ctrl.config.eventCardsById.values
      .where((c) => c.deck == deckId)
      .toList();
  final recentFromDeck =
      ctrl.cardHistory.where((r) => !r.isDisaster && r.deckId == deckId).toList();
  final accent = deckId == 'courierPost' || deckId == 'tradeWinds'
      ? const Color(0xFF475569)
      : const Color(0xFF7B4E28);

  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 580),
        child: ParchmentGameCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(15)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: CardStackIcon(
                        deckId: deckId,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$title Stack',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            discardCount > 0
                                ? '$remaining in stack • $discardCount discarded'
                                : '$remaining cards in stack • Shuffles back under',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  shrinkWrap: true,
                  children: [
                    if (recentFromDeck.isNotEmpty) ...[
                      const Text(
                        'Recently Drawn',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: AppColors.mutedText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final rec in recentFromDeck.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              showCardDrawDialog(context, rec);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  PlayerTokenIcon(
                                    token: rec.actorToken,
                                    size: 16,
                                    color: AppColors.soilDark,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${rec.actorName}: ${rec.title}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: AppColors.soilDark,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    rec.effectBadge,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      'All Cards in $title (${cards.length})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: AppColors.mutedText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final card in cards)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.soilDark.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    card.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                      color: AppColors.soilDark,
                                    ),
                                  ),
                                ),
                                if (card.keepable)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.harvestGold
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      'Keepable',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.soilDark,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              card.description,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.mutedText,
                              ),
                            ),
                          ],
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

class _AnimatedCardRevealDialog extends StatefulWidget {
  final DrawnCardRecord card;

  const _AnimatedCardRevealDialog({required this.card});

  @override
  State<_AnimatedCardRevealDialog> createState() =>
      _AnimatedCardRevealDialogState();
}

class _AnimatedCardRevealDialogState extends State<_AnimatedCardRevealDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final headerColor = card.isDisaster
        ? AppColors.terracotta
        : (card.deckId == 'courierPost' || card.deckId == 'tradeWinds'
            ? const Color(0xFF475569)
            : const Color(0xFF7B4E28));

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Material(
          color: Colors.transparent,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_ctrl.value);
              final angle = (1.0 - t) * math.pi;
              final showFront = angle <= math.pi / 2;
              final scale = 0.84 + 0.16 * Curves.easeOutBack.transform(t);

              return Transform.scale(
                scale: scale,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateY(showFront ? angle : angle - math.pi),
                  child: showFront
                      ? _buildFront(context, card, headerColor)
                      : _buildBack(card, headerColor),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String _cardArtAsset(DrawnCardRecord card) {
    if (card.isDisaster) return GameArtPaths.cardWeatherDisaster;
    if (card.deckId == 'courierPost' || card.deckId == 'tradeWinds') {
      return GameArtPaths.cardCourierPost;
    }
    return GameArtPaths.cardFarmersGuild;
  }

  Widget _buildBack(DrawnCardRecord card, Color accent) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 330),
      child: ParchmentGameCard(
        padding: const EdgeInsets.all(10),
        fillColor: accent,
        borderColor: AppColors.soilDark,
        child: AspectRatio(
          aspectRatio: 0.78,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.brassGold.withValues(alpha: 0.9),
                width: 2.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  _cardArtAsset(card),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: accent,
                    alignment: Alignment.center,
                    child: card.isDisaster
                        ? const Icon(
                            Icons.thunderstorm_rounded,
                            size: 56,
                            color: Colors.white,
                          )
                        : CardStackIcon(
                            deckId: card.deckId,
                            size: 56,
                            color: Colors.white,
                          ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                    child: Text(
                      card.deckTitle.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.brassGold,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.8,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFront(
      BuildContext context, DrawnCardRecord card, Color headerColor) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: ParchmentGameCard(
        padding: EdgeInsets.zero,
        borderColor: AppColors.soilDark,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Card Deck Header
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: headerColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(15)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.brassGold.withValues(alpha: 0.9),
                        width: 1.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      _cardArtAsset(card),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Colors.white.withValues(alpha: 0.18),
                        alignment: Alignment.center,
                        child: card.isDisaster
                            ? const Icon(
                                Icons.thunderstorm_rounded,
                                color: Colors.white,
                                size: 22,
                              )
                            : CardStackIcon(
                                deckId: card.deckId,
                                color: Colors.white,
                                size: 22,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.deckTitle.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          card.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                children: [
                  // Actor badge with farm object token
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.soilDark.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlayerTokenIcon(
                          token: card.actorToken,
                          size: 16,
                          color: AppColors.soilDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Drawn for ${card.actorName}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.soilDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Card Description Box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.soilDark.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      card.description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Effect summary pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: headerColor.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: headerColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      card.effectBadge,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: headerColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (card.isDisaster)
                    TactileGameButton.amber(
                      label: 'Brace for Impact',
                      icon: Icons.check_circle_rounded,
                      minHeight: 46,
                      onPressed: () => Navigator.of(context).pop(),
                    )
                  else
                    TactileGameButton(
                      label: 'Collect & Continue',
                      icon: Icons.check_circle_rounded,
                      minHeight: 46,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive tappable mini-card banner displayed on the Board screen
/// whenever an Event or Disaster card has been drawn.
class LatestCardBanner extends StatelessWidget {
  final DrawnCardRecord card;
  final VoidCallback onTap;

  const LatestCardBanner({
    super.key,
    required this.card,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = card.isDisaster
        ? AppColors.terracotta
        : (card.deckId == 'courierPost' || card.deckId == 'tradeWinds'
            ? const Color(0xFF475569)
            : const Color(0xFF7B4E28));

    return GestureDetector(
      onTap: onTap,
      child: ParchmentGameCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        fillColor: card.isDisaster
            ? const Color(0xFFFFF1ED)
            : const Color(0xFFF6F9FF),
        borderColor: tint,
        child: Row(
          children: [
            Container(
              width: 34,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: tint, width: 1.4),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                card.isDisaster
                    ? GameArtPaths.cardWeatherDisaster
                    : (card.deckId == 'courierPost' ||
                            card.deckId == 'tradeWinds'
                        ? GameArtPaths.cardCourierPost
                        : GameArtPaths.cardFarmersGuild),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: tint,
                  alignment: Alignment.center,
                  child: card.isDisaster
                      ? const Icon(
                          Icons.thunderstorm_rounded,
                          color: Colors.white,
                          size: 18,
                        )
                      : CardStackIcon(
                          deckId: card.deckId,
                          color: Colors.white,
                          size: 18,
                        ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${card.deckTitle}: ${card.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12.5,
                            color: AppColors.soilDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${card.actorName} • ${card.effectBadge}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: tint,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: tint.withValues(alpha: 0.4)),
              ),
              child: Text(
                'View',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: tint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
