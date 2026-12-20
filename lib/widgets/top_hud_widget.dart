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
                // 1. Profile Avatar & Level Pill
                InkWell(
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
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 105),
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
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // 2. Rating Badge (ELO Trophy)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161E2D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF45AAF2).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🏆', style: TextStyle(fontSize: 11)),
                      const SizedBox(width: 3),
                      Text(
                        '${user.rating}',
                        style: const TextStyle(
                          color: Color(0xFF45AAF2),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),

                // 3. Coins Balance Pill
                InkWell(
                  onTap: onCoinsTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161E2D),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF7B731).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🪙', style: TextStyle(fontSize: 11)),
                        const SizedBox(width: 3),
                        Text(
                          '${user.coins}',
                          style: const TextStyle(
                            color: Color(0xFFF7B731),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(Icons.add_circle, color: Color(0xFF2ED573), size: 12),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 6),

                // 4. Gems Balance Pill
                InkWell(
                  onTap: onGemsTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161E2D),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF00D2D3).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('💎', style: TextStyle(fontSize: 11)),
                        const SizedBox(width: 3),
                        Text(
                          '${user.gems}',
                          style: const TextStyle(
                            color: Color(0xFF00D2D3),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(Icons.add_circle, color: Color(0xFF2ED573), size: 12),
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
