import 'package:flutter/material.dart';
import '../bot/chess_bot.dart';
import '../engine/chess_piece.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../widgets/top_hud_widget.dart';
import 'game_screen.dart';
import 'online_lobby_screen.dart';
import 'inventory_screen.dart';
import 'daily_puzzle_screen.dart';
import '../services/daily_puzzle_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AudioService _audio = AudioService();
  final AuthService _auth = AuthService();

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _showDailyBonusDialog() {
    final user = _auth.currentUser;
    final canClaim = user.lastDailyBonusDate != utcDayKey();

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: const Color(0xFF1E232B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7B731).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFF7B731), width: 2),
                  ),
                  child: const Center(
                    child: Text('🎁', style: TextStyle(fontSize: 34)),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Daily Login Reward',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  canClaim
                      ? 'Welcome back! Claim your daily reward to level up and unlock new board themes.'
                      : 'You already claimed your reward for today! Check back tomorrow for more coins.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF14181F),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF7B731).withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🪙', style: TextStyle(fontSize: 22)),
                      SizedBox(width: 8),
                      Text(
                        '+200 Coins',
                        style: TextStyle(
                          color: Color(0xFFF7B731),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 14),
                      Text(
                        '⭐ +30 XP',
                        style: TextStyle(
                          color: Color(0xFF2ED573),
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: canClaim
                      ? () async {
                          final result = await _auth.claimDailyBonus(coinsReward: 200, xpReward: 30);
                          if (result.ok) _audio.playCapture();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(result.ok
                                    ? '🎉 Claimed 200 Coins & 30 XP!'
                                    : (result.message ?? 'The bonus could not be claimed. Try again.')),
                                backgroundColor: result.ok ? const Color(0xFF2ED573) : const Color(0xFFFF4757),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      : () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canClaim ? const Color(0xFF2ED573) : const Color(0xFF2B323D),
                    foregroundColor: canClaim ? Colors.black : Colors.white70,
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    canClaim ? 'Claim Reward' : 'Close',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _startVsBot() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E232B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        BotDifficulty selectedDiff = BotDifficulty.medium;
        PieceColor selectedColor = PieceColor.white;

        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Play vs Chess Bot',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),

                  const Text('Difficulty Level:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  Row(
                    children: BotDifficulty.values.map((diff) {
                      final isSelected = selectedDiff == diff;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InkWell(
                            onTap: () => setModalState(() => selectedDiff = diff),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF2B323D),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  diff.displayName,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isSelected ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  const Text('Play As:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildColorOption(
                        'White',
                        PieceColor.white,
                        selectedColor == PieceColor.white,
                        () => setModalState(() => selectedColor = PieceColor.white),
                      ),
                      const SizedBox(width: 8),
                      _buildColorOption(
                        'Black',
                        PieceColor.black,
                        selectedColor == PieceColor.black,
                        () => setModalState(() => selectedColor = PieceColor.black),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      final myName = _auth.currentUser.name;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (c) => GameScreen(
                            mode: GameMode.vsBot,
                            botDifficulty: selectedDiff,
                            playerColor: selectedColor,
                            initialTimeSeconds: 0,
                            whitePlayerName: selectedColor == PieceColor.white ? myName : null,
                            blackPlayerName: selectedColor == PieceColor.black ? myName : null,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2ED573),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Start Match', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildColorOption(String label, PieceColor color, bool isSelected, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF45AAF2) : const Color(0xFF2B323D),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showRulesGuide() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E232B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: ListView(
                controller: scrollCtrl,
                children: [
                  const Text(
                    'FIDE Chess Rules Guide',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildRuleSection('Special Rules Supported', [
                    'Castling (Kingside & Queenside): King moves two squares toward rook; neither piece may have moved, and squares traversed must not be under attack.',
                    'En Passant: A pawn moving two squares can be captured diagonally by an enemy pawn on the fifth rank immediately on the next move.',
                    'Pawn Promotion: Reaching the 8th rank promotes a pawn to Queen, Rook, Bishop, or Knight.',
                    'Draw Conditions: 50-move rule, threefold repetition, stalemate, and insufficient material (e.g. K vs K, K+B vs K, K+N vs K).',
                  ]),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRuleSection(String title, List<String> rules) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Color(0xFF2ED573), fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...rules.map(
          (r) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• ', style: TextStyle(color: Colors.white70, fontSize: 16)),
                Expanded(child: Text(r, style: const TextStyle(color: Colors.white70, fontSize: 14))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFF14181F),
      body: SafeArea(
        child: Column(
          children: [
            // Top Persistent Gaming HUD
            TopHudWidget(onDailyBonusTap: _showDailyBonusDialog),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Mini Stats Banner
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF181D24),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2B323D)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildQuickStat('Matches', '${user.totalGames}'),
                          _buildDivider(),
                          _buildQuickStat('Wins', '${user.wins}', color: const Color(0xFF2ED573)),
                          _buildDivider(),
                          _buildQuickStat('Win Rate', '${user.winRate.toStringAsFixed(0)}%'),
                          _buildDivider(),
                          _buildQuickStat('Streak', '${user.currentStreak} 🔥', color: Colors.orangeAccent),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Daily Puzzle Callout Card
                    InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const DailyPuzzleScreen()),
                        );
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1E3799), Color(0xFF0C2461)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF00D2D3).withValues(alpha: 0.6)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00D2D3).withValues(alpha: 0.15),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00D2D3).withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.extension_rounded, color: Color(0xFF00D2D3), size: 28),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Text(
                                        'DAILY CHESS PUZZLE',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                      SizedBox(width: 6),
                                      Text('⭐', style: TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${DailyPuzzleService().todaysPuzzle.title}. Win 150 coins',
                                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00D2D3),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'SOLVE',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Game Title Banner
                    Center(
                      child: Column(
                        children: [
                          const Text(
                            'GRANDMASTER CHESS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Online Multiplayer • Tactical AI • Daily Puzzles',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),

                    // Game Mode Cards
                    _buildModeCard(
                      title: 'Play Online',
                      subtitle: 'Bullet, Blitz, Rapid • Matchmaking & Rooms',
                      icon: Icons.bolt,
                      color: const Color(0xFF2ED573),
                      badge: '2,450 ONLINE',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (ctx) => const OnlineLobbyScreen()),
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    _buildModeCard(
                      title: 'Play vs Computer',
                      subtitle: 'Practice against Beginner, Casual, or Master bot',
                      icon: Icons.smart_toy_outlined,
                      color: const Color(0xFF45AAF2),
                      badge: 'OFFLINE AI',
                      onTap: _startVsBot,
                    ),
                    const SizedBox(height: 12),

                    _buildModeCard(
                      title: 'Pass & Play',
                      subtitle: '2 Players on the same device screen',
                      icon: Icons.people_outline,
                      color: const Color(0xFFF7B731),
                      badge: 'LOCAL',
                      onTap: () {
                        final myName = _auth.currentUser.name;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (ctx) => GameScreen(
                              mode: GameMode.passAndPlay,
                              initialTimeSeconds: 600,
                              whitePlayerName: myName,
                              blackPlayerName: 'Player 2',
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    _buildModeCard(
                      title: 'Themes & Inventory',
                      subtitle: 'Unlock custom boards and player avatars',
                      icon: Icons.palette_outlined,
                      color: const Color(0xFF9C27B0),
                      badge: 'SHOP',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (ctx) => const InventoryScreen()),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // Rules & Sound row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: _showRulesGuide,
                          icon: const Icon(Icons.menu_book_outlined, color: Colors.white70, size: 18),
                          label: const Text('FIDE Rules', style: TextStyle(color: Colors.white70)),
                        ),
                        const SizedBox(width: 16),
                        TextButton.icon(
                          onPressed: () {
                            setState(() => _audio.toggleSound());
                          },
                          icon: Icon(
                            _audio.soundEnabled ? Icons.volume_up : Icons.volume_off,
                            color: Colors.white70,
                            size: 18,
                          ),
                          label: Text(
                            _audio.soundEnabled ? 'Sound On' : 'Sound Off',
                            style: const TextStyle(color: Colors.white70),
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
      ),
    );
  }

  Widget _buildQuickStat(String label, String value, {Color? color}) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color ?? Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(width: 1, height: 24, color: const Color(0xFF2B323D));
  }

  Widget _buildModeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String badge,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E232B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2B323D)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            color: color,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}
