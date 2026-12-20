import 'package:flutter/material.dart';
import '../../models/board_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/buttons/clash_button.dart';

class InventoryTab extends StatefulWidget {
  const InventoryTab({super.key});

  @override
  State<InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<InventoryTab> {
  int _categoryIndex = 0; // 0: Themes, 1: Piece Sets, 2: Avatars

  final List<String> _avatars = const [
    '♚', '♛', '♜', '♝', '♞', '♟', '🦁', '🐉', '🦅', '👑', '🐺', '⚡'
  ];

  final List<Map<String, dynamic>> _pieceSets = [
    {
      'id': 'classic_staunton',
      'name': 'Staunton Classic',
      'description': 'Tournament regulation standard design',
      'price': 0,
      'glyphs': '♚ ♛ ♜ ♝ ♞ ♟',
    },
    {
      'id': 'neo_geometric',
      'name': 'Neo Geometric',
      'description': 'Minimalist cyber vectors with sharp angles',
      'price': 400,
      'glyphs': '▲ ◆ ■ ● ★ ❖',
    },
    {
      'id': 'royal_gilded',
      'name': 'Royal Gilded',
      'description': 'Imperial gold plated brass pieces',
      'price': 900,
      'glyphs': '👑 ⚜️ 🏰 🗡️ 🛡️ ⚔️',
    },
    {
      'id': 'cyber_hologram',
      'name': 'Cyber Hologram',
      'description': 'Futuristic glowing neon holographic pieces',
      'price': 1500,
      'glyphs': '⚡ 🔮 💠 🪐 🛰️ 🛸',
    },
  ];

  void _handleBuyTheme(BoardThemeData theme) async {
    final user = AuthService().currentUser;
    if (user.coins < theme.price) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Not enough coins! Need ${theme.price - user.coins} more 🪙.'),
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

  void _handleBuyPieceSet(Map<String, dynamic> pieceSet) async {
    final user = AuthService().currentUser;
    final int price = pieceSet['price'] as int;
    final String id = pieceSet['id'] as String;

    if (user.coins < price) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Not enough coins! Need ${price - user.coins} more 🪙.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final success = await AuthService().buyPieceSet(id, price);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unlocked piece set: ${pieceSet['name']}!'),
          backgroundColor: const Color(0xFF2ED573),
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() {});
    }
  }

  void _handleEquipPieceSet(Map<String, dynamic> pieceSet) async {
    final String id = pieceSet['id'] as String;
    await AuthService().equipPieceSet(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Equipped piece set: ${pieceSet['name']}!'),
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
          backgroundColor: const Color(0xFF0C101A),
          body: Column(
            children: [
              // Category Switcher Strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: const Color(0xFF101624),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildCategoryPill(
                        index: 0,
                        title: 'Themes',
                        icon: '🎨',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildCategoryPill(
                        index: 1,
                        title: 'Piece Sets',
                        icon: '♟️',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildCategoryPill(
                        index: 2,
                        title: 'Avatars',
                        icon: '👑',
                      ),
                    ),
                  ],
                ),
              ),

              // Content Body
              Expanded(
                child: _categoryIndex == 0
                    ? _buildThemesView(user.equippedThemeId, user.unlockedThemes, user.coins)
                    : _categoryIndex == 1
                        ? _buildPieceSetsView(user.equippedPieceSetId, user.unlockedPieceSets, user.coins)
                        : _buildAvatarsView(user.avatar),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoryPill({required int index, required String title, required String icon}) {
    final isSelected = _categoryIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _categoryIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF182234),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF2C394F),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemesView(String equippedId, List<String> unlockedThemes, int coins) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: BoardThemeData.allThemes.length,
      itemBuilder: (context, idx) {
        final theme = BoardThemeData.allThemes[idx];
        final isUnlocked = theme.price == 0 || unlockedThemes.contains(theme.id);
        final isEquipped = equippedId == theme.id;
        final canAfford = coins >= theme.price;

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF131926),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isEquipped
                  ? const Color(0xFF2ED573)
                  : const Color(0xFF253248),
              width: isEquipped ? 2 : 1.5,
            ),
          ),
          child: Row(
            children: [
              // 4-Square Board Preview
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8.5),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: Container(color: theme.lightSquareColor)),
                            Expanded(child: Container(color: theme.darkSquareColor)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: Container(color: theme.darkSquareColor)),
                            Expanded(child: Container(color: theme.lightSquareColor)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Theme info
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
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isEquipped) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2ED573).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'ACTIVE',
                              style: TextStyle(
                                color: Color(0xFF2ED573),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      theme.description,
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    const SizedBox(height: 6),
                    if (!isUnlocked)
                      Text(
                        '🪙 ${theme.price} Coins',
                        style: TextStyle(
                          color: canAfford ? const Color(0xFFFFD700) : Colors.white38,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),

              // Action ClashButton
              SizedBox(
                width: 95,
                child: isEquipped
                    ? const Icon(Icons.check_circle, color: Color(0xFF2ED573), size: 28)
                    : isUnlocked
                        ? ClashButton(
                            text: 'EQUIP',
                            style: ClashButtonStyle.blue,
                            height: 36,
                            fontSize: 11,
                            onPressed: () => _handleEquipTheme(theme),
                          )
                        : ClashButton(
                            text: 'UNLOCK',
                            style: ClashButtonStyle.gold,
                            height: 36,
                            fontSize: 11,
                            enabled: canAfford,
                            onPressed: () => _handleBuyTheme(theme),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPieceSetsView(String equippedSetId, List<String> unlockedSets, int coins) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _pieceSets.length,
      itemBuilder: (context, idx) {
        final pieceSet = _pieceSets[idx];
        final id = pieceSet['id'] as String;
        final name = pieceSet['name'] as String;
        final description = pieceSet['description'] as String;
        final price = pieceSet['price'] as int;
        final glyphs = pieceSet['glyphs'] as String;

        final isUnlocked = price == 0 || unlockedSets.contains(id);
        final isEquipped = equippedSetId == id;
        final canAfford = coins >= price;

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF131926),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isEquipped ? const Color(0xFF2ED573) : const Color(0xFF253248),
              width: isEquipped ? 2 : 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (isEquipped) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2ED573).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'ACTIVE',
                                style: TextStyle(
                                  color: Color(0xFF2ED573),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(description, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                  SizedBox(
                    width: 95,
                    child: isEquipped
                        ? const Icon(Icons.check_circle, color: Color(0xFF2ED573), size: 28)
                        : isUnlocked
                            ? ClashButton(
                                text: 'EQUIP',
                                style: ClashButtonStyle.blue,
                                height: 36,
                                fontSize: 11,
                                onPressed: () => _handleEquipPieceSet(pieceSet),
                              )
                            : ClashButton(
                                text: '🪙 $price',
                                style: ClashButtonStyle.gold,
                                height: 36,
                                fontSize: 11,
                                enabled: canAfford,
                                onPressed: () => _handleBuyPieceSet(pieceSet),
                              ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF090D15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(glyphs, style: const TextStyle(fontSize: 22, letterSpacing: 4)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvatarsView(String currentAvatar) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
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
                  content: Text('Avatar updated to $avatar!'),
                  backgroundColor: const Color(0xFF2ED573),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF1E2E44) : const Color(0xFF131926),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF253248),
                width: isSelected ? 2.5 : 1.5,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Text(avatar, style: const TextStyle(fontSize: 40)),
                ),
                if (isSelected)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(Icons.check_circle, color: Color(0xFF2ED573), size: 18),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
