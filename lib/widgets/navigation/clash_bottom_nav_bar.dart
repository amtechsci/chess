import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/audio_service.dart';

class ClashBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final int? shopBadgeCount;
  final int? communityBadgeCount;

  const ClashBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.shopBadgeCount,
    this.communityBadgeCount,
  });

  void _onTap(int index) {
    if (index == currentIndex) return;
    try {
      HapticFeedback.selectionClick();
      AudioService().playMove();
    } catch (_) {}
    onTabSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 74,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Background Bar Container
          Container(
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFF0F1522),
              border: const Border(
                top: BorderSide(color: Color(0xFF243044), width: 1.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                // Tab 0: Shop
                Expanded(
                  child: _buildBarItem(
                    index: 0,
                    icon: '📦',
                    label: 'Shop',
                    badge: shopBadgeCount != null && shopBadgeCount! > 0
                        ? '$shopBadgeCount'
                        : null,
                  ),
                ),

                // Tab 1: Inventory
                Expanded(
                  child: _buildBarItem(
                    index: 1,
                    icon: '🛡️',
                    label: 'Inventory',
                  ),
                ),

                // Center Spacer for elevated Play Button
                const SizedBox(width: 76),

                // Tab 3: Community
                Expanded(
                  child: _buildBarItem(
                    index: 3,
                    icon: '👥',
                    label: 'Community',
                    badge: communityBadgeCount != null && communityBadgeCount! > 0
                        ? '$communityBadgeCount'
                        : null,
                  ),
                ),

                // Tab 4: Profile
                Expanded(
                  child: _buildBarItem(
                    index: 4,
                    icon: '👤',
                    label: 'Profile',
                  ),
                ),
              ],
            ),
          ),

          // Center Elevated Battle / Play Button (+18px elevation)
          Positioned(
            top: 0,
            child: GestureDetector(
              onTap: () => _onTap(2),
              child: _buildElevatedBattleButton(currentIndex == 2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarItem({
    required int index,
    required String icon,
    required String label,
    String? badge,
  }) {
    final isSelected = currentIndex == index;

    return InkWell(
      onTap: () => _onTap(index),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2ED573).withValues(alpha: 0.15)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  icon,
                  style: TextStyle(
                    fontSize: isSelected ? 22 : 20,
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  top: -4,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF3B30),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? const Color(0xFF2ED573) : Colors.white60,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildElevatedBattleButton(bool isSelected) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFFD700),
                Color(0xFFFFA500),
                Color(0xFFCC7000),
              ],
            ),
            border: Border.all(
              color: isSelected ? Colors.white : const Color(0xFF5A2A00),
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF9500).withValues(alpha: 0.5),
                blurRadius: isSelected ? 14 : 8,
                spreadRadius: isSelected ? 2 : 0,
                offset: const Offset(0, 3),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 6,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Text(
              '⚔️',
              style: TextStyle(fontSize: 28),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'BATTLE',
          style: TextStyle(
            color: isSelected ? const Color(0xFFFFD700) : Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
            shadows: const [
              Shadow(
                color: Color(0xFF3E1E00),
                offset: Offset(0, 1),
                blurRadius: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
