import 'package:flutter/material.dart';
import '../models/board_theme.dart';
import '../services/auth_service.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<String> _avatars = const [
    '♚', '♛', '♜', '♝', '♞', '♟', '🦁', '🐉', '🦅', '👑', '🐺', '⚡'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleBuyTheme(BoardThemeData theme) async {
    final user = AuthService().currentUser;
    if (user.coins < theme.price) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Not enough coins! You need ${theme.price - user.coins} more coins.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final success = await AuthService().buyTheme(theme.id, theme.price);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unlocked and equipped ${theme.name}!'),
          backgroundColor: const Color(0xFF2ED573),
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() {});
    }
  }

  void _handleEquipTheme(BoardThemeData theme) async {
    await AuthService().equipTheme(theme.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Equipped ${theme.name}!'),
          backgroundColor: const Color(0xFF45AAF2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService(),
      builder: (context, _) {
        final user = AuthService().currentUser;

        return Scaffold(
          backgroundColor: const Color(0xFF14181F),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1E232B),
            elevation: 0,
            title: const Text(
              'Inventory & Shop',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF14181F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF7B731).withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Text('🪙', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 4),
                    Text(
                      '${user.coins}',
                      style: const TextStyle(
                        color: Color(0xFFF7B731),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: const Color(0xFF2ED573),
              indicatorWeight: 3,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              tabs: const [
                Tab(icon: Icon(Icons.grid_4x4), text: 'Board Themes'),
                Tab(icon: Icon(Icons.account_circle_outlined), text: 'Player Avatars'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildThemesTab(user.equippedThemeId, user.unlockedThemes, user.coins),
              _buildAvatarsTab(user.avatar),
            ],
          ),
        );
      },
    );
  }

  Widget _buildThemesTab(String equippedId, List<String> unlockedThemes, int coins) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: BoardThemeData.allThemes.length,
      itemBuilder: (context, idx) {
        final theme = BoardThemeData.allThemes[idx];
        final isUnlocked = theme.price == 0 || unlockedThemes.contains(theme.id);
        final isEquipped = equippedId == theme.id;
        final canAfford = coins >= theme.price;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E232B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isEquipped
                  ? const Color(0xFF2ED573)
                  : const Color(0xFF2B323D),
              width: isEquipped ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              // Mini board preview
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(width: 38, height: 38, color: theme.lightSquareColor),
                          Container(width: 38, height: 38, color: theme.darkSquareColor),
                        ],
                      ),
                      Row(
                        children: [
                          Container(width: 38, height: 38, color: theme.darkSquareColor),
                          Container(width: 38, height: 38, color: theme.lightSquareColor),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 14),

              // Info & Description
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          theme.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isEquipped) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2ED573).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'ACTIVE',
                              style: TextStyle(
                                color: Color(0xFF2ED573),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      theme.description,
                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    if (!isUnlocked)
                      Row(
                        children: [
                          const Text('🪙', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 4),
                          Text(
                            '${theme.price} Coins',
                            style: TextStyle(
                              color: canAfford ? const Color(0xFFF7B731) : Colors.white38,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // Action button
              if (isEquipped)
                const Icon(Icons.check_circle, color: Color(0xFF2ED573), size: 28)
              else if (isUnlocked)
                ElevatedButton(
                  onPressed: () => _handleEquipTheme(theme),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF45AAF2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  child: const Text('Equip', style: TextStyle(fontWeight: FontWeight.bold)),
                )
              else
                ElevatedButton(
                  onPressed: canAfford ? () => _handleBuyTheme(theme) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF7B731),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  child: Text(
                    canAfford ? 'Unlock' : 'Locked',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvatarsTab(String currentAvatar) {
    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 1.0,
      ),
      itemCount: _avatars.length,
      itemBuilder: (context, idx) {
        final avatar = _avatars[idx];
        final isSelected = currentAvatar == avatar;

        return InkWell(
          onTap: () async {
            await AuthService().updateProfile(avatar: avatar);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Avatar updated to $avatar'),
                  backgroundColor: const Color(0xFF2ED573),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF23303D) : const Color(0xFF1E232B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF2B323D),
                width: isSelected ? 2.5 : 1,
              ),
            ),
            child: Center(
              child: Text(
                avatar,
                style: const TextStyle(fontSize: 42),
              ),
            ),
          ),
        );
      },
    );
  }
}
