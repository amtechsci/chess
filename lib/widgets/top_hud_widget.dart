import 'package:flutter/material.dart';
import '../models/elo_division.dart';
import '../services/auth_service.dart';

class TopHudWidget extends StatelessWidget {
  final VoidCallback? onProfileTap;
  final VoidCallback? onCoinsTap;
  final VoidCallback? onGemsTap;
  final VoidCallback? onDailyBonusTap;
  final VoidCallback? onInventoryTap;

  const TopHudWidget({
    super.key,
    this.onProfileTap,
    this.onCoinsTap,
    this.onGemsTap,
    this.onDailyBonusTap,
    this.onInventoryTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService(),
      builder: (context, _) {
        final user = AuthService().currentUser;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            color: Color(0xFF101622),
            border: Border(bottom: BorderSide(color: Color(0xFF222C3E), width: 1.5)),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                // 1. Profile Avatar & Level Pill. It takes the free space, so a
                // long name shortens instead of pushing the pills off screen.
                Expanded(
                  child: Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                  onTap: onProfileTap,
                  borderRadius: BorderRadius.circular(20),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF2C394E), Color(0xFF1A2332)],
                              ),
                              border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
                            ),
                            child: Center(
                              child: Text(
                                user.avatar,
                                style: const TextStyle(fontSize: 20),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2ED573),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.black, width: 1),
                              ),
                              child: Text(
                                '${user.level}',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                            Text(
                              EloDivision.getDivision(user.rating).name,
                              style: TextStyle(
                                color: EloDivision.getDivision(user.rating).accentColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ),
                ),

                const SizedBox(width: 8),

                // 2. Rating, 3. Coins, 4. Gems. Big balances are shortened
                // (12.5K), and on the narrowest phones the pills shrink a
                // little so the avatar and name always keep ~100dp.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: (MediaQuery.sizeOf(context).width - 24 - 108).clamp(120.0, double.infinity),
                  ),
                  child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                _HudPill(
                  icon: '🏆',
                  value: '${user.rating}',
                  color: const Color(0xFF45AAF2),
                  semanticLabel: 'Rating ${user.rating}',
                ),
                const SizedBox(width: 5),
                _HudPill(
                  icon: '🪙',
                  value: compactHudNumber(user.coins),
                  color: const Color(0xFFF7B731),
                  showAdd: true,
                  onTap: onCoinsTap,
                  semanticLabel: '${user.coins} coins. Open the shop',
                ),
                const SizedBox(width: 5),
                _HudPill(
                  icon: '💎',
                  value: compactHudNumber(user.gems),
                  color: const Color(0xFF00D2D3),
                  showAdd: true,
                  onTap: onGemsTap,
                  semanticLabel: '${user.gems} gems. Open the shop',
                ),
                  ],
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

/// Shortens a balance for the top bar: 9950 stays 9950, 12500 becomes 12.5K,
/// 3400000 becomes 3.4M.
String compactHudNumber(int value) {
  if (value < 10000) return '$value';
  String trim(double v) {
    final text = v.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  if (value < 1000000) return '${trim(value / 1000)}K';
  return '${trim(value / 1000000)}M';
}

class _HudPill extends StatelessWidget {
  final String icon;
  final String value;
  final Color color;
  final bool showAdd;
  final VoidCallback? onTap;
  final String semanticLabel;

  const _HudPill({
    required this.icon,
    required this.value,
    required this.color,
    required this.semanticLabel,
    this.showAdd = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF161E2D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 12)),
          const SizedBox(width: 3),
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (showAdd) ...[
            const SizedBox(width: 3),
            const Icon(Icons.add_circle, color: Color(0xFF2ED573), size: 13),
          ],
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      excludeSemantics: true,
      child: onTap == null
          ? pill
          // A 40dp tall tap area, easier to hit than the old 22dp pill.
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Center(widthFactor: 1, child: pill),
              ),
            ),
    );
  }
}
