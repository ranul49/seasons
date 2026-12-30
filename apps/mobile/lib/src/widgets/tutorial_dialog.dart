import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../theme.dart';
import 'art_assets.dart';
import 'cartoon_chrome.dart';

/// Interactive 4-step illustrated tutorial walkthrough explaining core rules:
/// 0/2 Start-pass buy lock, Planting/Depot storage, Market Stall selling, and Color Sets.
Future<void> showInteractiveTutorialDialog(
  BuildContext context, {
  required GameConfig config,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: _InteractiveTutorialCard(config: config),
      ),
    ),
  );
}

class _InteractiveTutorialCard extends StatefulWidget {
  final GameConfig config;

  const _InteractiveTutorialCard({required this.config});

  @override
  State<_InteractiveTutorialCard> createState() =>
      _InteractiveTutorialCardState();
}

class _InteractiveTutorialCardState extends State<_InteractiveTutorialCard> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final rules = widget.config.rules;
    final steps = [
      (
        title: '1. Quiet Laps & Auctions',
        badge: '${rules.lapsBeforeBuy} Start Passes',
        color: AppColors.leafGreen,
        art: const TileArtIcon(type: TileType.start, size: 72),
        summary:
            'Every farmer must pass Harvest Gate (Start) ${rules.lapsBeforeBuy} times before buying properties directly after rolling.',
        tip:
            'Tip: Even while locked at 0/${rules.lapsBeforeBuy}, you can STILL bid in live Auctions whenever another player declines to buy!',
      ),
      (
        title: '2. Plant & Depot Storage',
        badge: 'Storage Required',
        color: AppColors.skyBlue,
        art: const TileArtIcon(type: TileType.depot, size: 72),
        summary:
            'Plant crops on your farms during Planting season. Crops grow 1 step each round. You CANNOT harvest unless you have free Depot capacity.',
        tip:
            'Tip: Own a Depot (+${rules.depotCapacity} permanent space) or pay the toll at someone else\'s Depot for +${rules.depotCapacity} temporary space this season.',
      ),
      (
        title: '3. Market Stall Selling',
        badge: 'Stalls Only',
        color: AppColors.harvestGold,
        art: const TileArtIcon(type: TileType.marketStall, size: 72),
        summary:
            'You can only sell stored crops when you land on a Market Stall! Oldest batches sell first, and each batch drops that crop\'s price.',
        tip:
            'Tip: Harvest pushes prices down; Off-season pushes them up. Owning the Stall adds +\$${rules.marketSellBonus}/batch!',
      ),
      (
        title: '4. Sets, Upgrades & Storms',
        badge: 'Build Evenly',
        color: AppColors.terracotta,
        art: const TileArtIcon(
          type: TileType.farm,
          hasConservatory: true,
          size: 72,
        ),
        summary:
            'Own every farm in a color group for 2× unupgraded rent and +1 bonus batch per harvest! Upgrades must be built evenly: Soil → Irrigation → 1–4 Greenhouses → Conservatory.',
        tip:
            'Tip: Irrigation cuts disaster severity by 1, and each Greenhouse cuts it further by ${rules.greenhouseMitigationPercent}%.',
      ),
    ];

    final current = steps[_step];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.parchment,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.soilDark, width: 2.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
            decoration: BoxDecoration(
              color: current.color,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FARMER GUIDE • STEP ${_step + 1}/${steps.length}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      Text(
                        current.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 78,
                    height: 78,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: current.color.withValues(alpha: 0.6),
                        width: 2,
                      ),
                    ),
                    child: current.art,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    current.summary,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: AppColors.soilDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: current.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: current.color.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      current.tip,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < steps.length; i++)
                        Container(
                          width: i == _step ? 20 : 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i == _step
                                ? current.color
                                : AppColors.parchmentBorder,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (_step > 0)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _step--),
                            child: const Text('Back'),
                          ),
                        )
                      else
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Skip'),
                          ),
                        ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TactileGameButton(
                          label: _step < steps.length - 1
                              ? 'Next Tip'
                              : 'Start Farming!',
                          icon: _step < steps.length - 1
                              ? Icons.arrow_forward_rounded
                              : Icons.check_rounded,
                          minHeight: 42,
                          onPressed: () {
                            if (_step < steps.length - 1) {
                              setState(() => _step++);
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact inline clarity pill explaining why an action is locked or what is needed.
class ClarityHintBanner extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const ClarityHintBanner({
    super.key,
    required this.icon,
    required this.text,
    this.color = AppColors.skyBlue,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: AppColors.soilDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
