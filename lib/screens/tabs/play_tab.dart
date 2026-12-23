import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../bot/chess_bot.dart';
import '../../engine/chess_piece.dart';
import '../../models/elo_division.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../widgets/buttons/clash_button.dart';
import '../../widgets/isometric_arena_widget.dart';
import '../daily_puzzle_screen.dart';
import '../../services/daily_puzzle_service.dart';
import '../friends_screen.dart';
import '../game_screen.dart';
import '../online_lobby_screen.dart';

enum SelectedBattleMode {
  onlineBlitz(title: 'Online • Blitz', icon: '♟️', badge: '3m', mode: GameMode.online),
  onlineBullet(title: 'Online • Bullet', icon: '⚡', badge: '1m', mode: GameMode.online),
  onlineRapid(title: 'Online • Rapid', icon: '⏱️', badge: '10m', mode: GameMode.online),
  onlineNoTime(title: 'Online • Untimed', icon: '♾️', badge: '∞', mode: GameMode.online),
  vsComputer(title: 'vs Computer', icon: '🤖', badge: 'AI', mode: GameMode.vsBot),
  playWithFriends(title: 'With Friends', icon: '👥', badge: 'ROOM', mode: GameMode.online),
  passAndPlay(title: 'Pass & Play', icon: '📱', badge: '2P', mode: GameMode.passAndPlay);

  final String title;
  final String icon;
  final String badge;
  final GameMode mode;

  const SelectedBattleMode({
    required this.title,
    required this.icon,
    required this.badge,
    required this.mode,
  });
}

/// The clock an online mode starts with, in seconds (0 means untimed).
int onlineSecondsForMode(SelectedBattleMode mode) {
  switch (mode) {
    case SelectedBattleMode.onlineBullet:
      return 60;
    case SelectedBattleMode.onlineRapid:
      return 600;
    case SelectedBattleMode.onlineNoTime:
      return 0;
    case SelectedBattleMode.onlineBlitz:
    default:
      return 180;
  }
}

/// Bump this when the News text changes, so the dot shows again once.
const int kNewsVersion = 2;
const String kNewsSeenKey = 'news_seen_version';

class PlayTab extends StatefulWidget {
  final VoidCallback? onSwitchToShop;

  const PlayTab({
    super.key,
    this.onSwitchToShop,
  });

  @override
  State<PlayTab> createState() => _PlayTabState();
}

/// Text under the Play tab chest: time left, or Open! when it's ready.
String chestCountdownLabel(DateTime? readyAt, {DateTime? now}) {
  if (readyAt == null) return 'Open!';
  final left = readyAt.difference(now ?? DateTime.now());
  if (left.inSeconds <= 0) return 'Open!';
  final hours = left.inHours;
  final minutes = left.inMinutes % 60;
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${max(1, left.inMinutes)}m';
}

class _PlayTabState extends State<PlayTab> {
  SelectedBattleMode _currentMode = SelectedBattleMode.onlineBlitz;

  // Keeps the chest countdown on the Play tab up to date.
  Timer? _chestTicker;
  bool _claimingChest = false;
  // The News dot shows until the player has read the current news.
  bool _newsUnread = false;

  @override
  void initState() {
    super.initState();
    _chestTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    _loadNewsSeen();
  }

  Future<void> _loadNewsSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getInt(kNewsSeenKey) ?? 0;
      if (mounted) setState(() => _newsUnread = seen < kNewsVersion);
    } catch (_) {}
  }

  Future<void> _markNewsSeen() async {
    if (mounted) setState(() => _newsUnread = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kNewsSeenKey, kNewsVersion);
    } catch (_) {}
  }

  @override
  void dispose() {
    _chestTicker?.cancel();
    super.dispose();
  }

  void _launchSelectedMode() {
    switch (_currentMode) {
      case SelectedBattleMode.onlineBlitz:
      case SelectedBattleMode.onlineBullet:
      case SelectedBattleMode.onlineRapid:
      case SelectedBattleMode.onlineNoTime:
        _startOnlineMatchModal();
        break;
      case SelectedBattleMode.vsComputer:
        _startVsBot();
        break;
      case SelectedBattleMode.playWithFriends:
        _openFriendsScreen();
        break;
      case SelectedBattleMode.passAndPlay:
        _startPassAndPlay();
        break;
    }
  }

  void _showModeSelectionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101726),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Header
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Row(
                    children: [
                      Text('⚔️ ', style: TextStyle(fontSize: 18)),
                      Text(
                        'CHOOSE BATTLE MODE',
                        style: TextStyle(
                          color: Color(0xFFFFD700),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Mode 1: Online Multiplayer
                  _buildModalModeCard(
                    title: 'Play Online',
                    subtitle: 'Ranked & casual match with global players',
                    icon: Icons.public,
                    iconColor: const Color(0xFF2ED573),
                    badge: 'MULTIPLAYER',
                    badgeColor: const Color(0xFF2ED573),
                    isSelected: _currentMode == SelectedBattleMode.onlineBlitz ||
                        _currentMode == SelectedBattleMode.onlineBullet ||
                        _currentMode == SelectedBattleMode.onlineRapid ||
                        _currentMode == SelectedBattleMode.onlineNoTime,
                    onTap: () {
                      setState(() => _currentMode = SelectedBattleMode.onlineBlitz);
                      Navigator.of(ctx).pop();
                      _startOnlineMatchModal();
                    },
                  ),
                  const SizedBox(height: 8),

                  // Mode 2: Play vs Computer (Bot)
                  _buildModalModeCard(
                    title: 'Play vs Computer',
                    subtitle: 'Spar with Beginner, Casual & Master AI bots',
                    icon: Icons.smart_toy_outlined,
                    iconColor: const Color(0xFF45AAF2),
                    badge: 'OFFLINE AI',
                    badgeColor: const Color(0xFF45AAF2),
                    isSelected: _currentMode == SelectedBattleMode.vsComputer,
                    onTap: () {
                      setState(() => _currentMode = SelectedBattleMode.vsComputer);
                      Navigator.of(ctx).pop();
                      _startVsBot();
                    },
                  ),
                  const SizedBox(height: 8),

                  // Mode 3: Play with Friends (Custom Room)
                  _buildModalModeCard(
                    title: 'Play with Friends',
                    subtitle: 'Online friends list, private rooms & challenges',
                    icon: Icons.group_add_outlined,
                    iconColor: const Color(0xFFFF9500),
                    badge: 'ONLINE FRIENDS',
                    badgeColor: const Color(0xFFFF9500),
                    isSelected: _currentMode == SelectedBattleMode.playWithFriends,
                    onTap: () {
                      setState(() => _currentMode = SelectedBattleMode.playWithFriends);
                      Navigator.of(ctx).pop();
                      _openFriendsScreen();
                    },
                  ),
                  const SizedBox(height: 8),

                  // Mode 4: Pass & Play
                  _buildModalModeCard(
                    title: 'Pass & Play',
                    subtitle: 'Local 2-player hotseat match on this screen',
                    icon: Icons.screen_rotation_alt_outlined,
                    iconColor: const Color(0xFFA55EEA),
                    badge: '2 PLAYERS',
                    badgeColor: const Color(0xFFA55EEA),
                    isSelected: _currentMode == SelectedBattleMode.passAndPlay,
                    onTap: () {
                      setState(() => _currentMode = SelectedBattleMode.passAndPlay);
                      Navigator.of(ctx).pop();
                      _startPassAndPlay();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

  Widget _buildModalModeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required String badge,
    required Color badgeColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1E2A3E) : const Color(0xFF141D2B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFFFFD700) : const Color(0xFF26354D),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(color: badgeColor, fontSize: 8.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.check_circle : Icons.chevron_right,
              color: isSelected ? const Color(0xFFFFD700) : Colors.white24,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  void _startVsBot() {
    BotDifficulty selectedDiff = BotDifficulty.medium;
    PieceColor selectedColor = PieceColor.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141A28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Play vs Computer (Bot)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Difficulty Picker
                  const Text('Select Difficulty', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: BotDifficulty.values.map((diff) {
                      final isSelected = selectedDiff == diff;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => selectedDiff = diff),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF1E283C),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF2C394F),
                              ),
                            ),
                            child: Text(
                              diff.name.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isSelected ? Colors.black : Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Color Picker
                  const Text('Play As', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => selectedColor = PieceColor.white),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: selectedColor == PieceColor.white
                                  ? const Color(0xFF45AAF2)
                                  : const Color(0xFF1E283C),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(
                              child: Text(
                                '♔ White (First)',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => selectedColor = PieceColor.black),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: selectedColor == PieceColor.black
                                  ? const Color(0xFF45AAF2)
                                  : const Color(0xFF1E283C),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(
                              child: Text(
                                '♚ Black',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  ClashButton(
                    text: 'START MATCH',
                    style: ClashButtonStyle.gold,
                    height: 48,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      final myName = AuthService().currentUser.name;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (c) => GameScreen(
                            mode: GameMode.vsBot,
                            botDifficulty: selectedDiff,
                            playerColor: selectedColor,
                            initialTimeSeconds: 0, // Untimed for bot play
                            whitePlayerName: selectedColor == PieceColor.white ? myName : null,
                            blackPlayerName: selectedColor == PieceColor.black ? myName : null,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _startOnlineMatchModal() {
    int selectedTimeSeconds = onlineSecondsForMode(_currentMode);

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141A28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Text('⚡ ', style: TextStyle(fontSize: 18)),
                      const Expanded(
                        child: Text(
                          'Play Online Match',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2ED573).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF2ED573)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('● ', style: TextStyle(color: Color(0xFF2ED573), fontSize: 10)),
                            Text('LIVE', style: TextStyle(color: Color(0xFF2ED573), fontSize: 9.5, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Time Control Picker (Bullet, Blitz, Rapid, No Time)
                  const Text('Select Time Control', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildOnlineTimeControlOption(
                        label: '1 MIN',
                        subLabel: 'BULLET',
                        seconds: 60,
                        currentSec: selectedTimeSeconds,
                        onTap: () => setModalState(() => selectedTimeSeconds = 60),
                      ),
                      const SizedBox(width: 6),
                      _buildOnlineTimeControlOption(
                        label: '3 MIN',
                        subLabel: 'BLITZ',
                        seconds: 180,
                        currentSec: selectedTimeSeconds,
                        onTap: () => setModalState(() => selectedTimeSeconds = 180),
                      ),
                      const SizedBox(width: 6),
                      _buildOnlineTimeControlOption(
                        label: '10 MIN',
                        subLabel: 'RAPID',
                        seconds: 600,
                        currentSec: selectedTimeSeconds,
                        onTap: () => setModalState(() => selectedTimeSeconds = 600),
                      ),
                      const SizedBox(width: 6),
                      _buildOnlineTimeControlOption(
                        label: 'NO TIME',
                        subLabel: 'UNTIMED',
                        seconds: 0,
                        currentSec: selectedTimeSeconds,
                        onTap: () => setModalState(() => selectedTimeSeconds = 0),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'You play a real person on the same clock. Colors are picked at random.',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  const SizedBox(height: 20),

                  ClashButton(
                    text: 'START MATCH',
                    style: ClashButtonStyle.gold,
                    height: 48,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _startOnlineMatchmaking(selectedTimeSeconds);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// RANKED starts a rated online game on the selected online clock (Blitz
  /// when an offline mode is selected). Guests are told it will be unrated.
  void _startRankedMatch() {
    final seconds = _currentMode.mode == GameMode.online && _currentMode != SelectedBattleMode.playWithFriends
        ? onlineSecondsForMode(_currentMode)
        : 180;
    if (!AuthService().isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ranked games need a phone account. As a guest, this game is unrated.'),
        ),
      );
    }
    _startOnlineMatchmaking(seconds);
  }

  /// Opens the real online lobby and starts looking for a person to play.
  void _startOnlineMatchmaking(int selectedTimeSeconds) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (c) => OnlineLobbyScreen(autoQuickMatchSeconds: selectedTimeSeconds),
      ),
    );
  }

  Widget _buildOnlineTimeControlOption({
    required String label,
    required String subLabel,
    required int seconds,
    required int currentSec,
    required VoidCallback onTap,
  }) {
    final isSelected = seconds == currentSec;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF1E283C),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF2C394F),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.black : Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.black87 : Colors.white54,
                  fontWeight: FontWeight.w600,
                  fontSize: 8.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFriendsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => const FriendsScreen(),
      ),
    );
  }

  void _startPassAndPlay() {
    final myName = AuthService().currentUser.name;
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
  }

  void _openDailyPuzzle() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => const DailyPuzzleScreen(),
      ),
    );
  }

  void _showTrophyRoadModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101726),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final user = AuthService().currentUser;
        final currentDiv = EloDivision.getDivision(user.rating);

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Text('🏆 ', style: TextStyle(fontSize: 18)),
                  Text(
                    'ELO TIERS & DIVISIONS',
                    style: TextStyle(
                      color: Color(0xFFFFD700),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: EloDivision.all.length,
                  itemBuilder: (context, idx) {
                    final div = EloDivision.all[idx];
                    final isCurrent = div.id == currentDiv.id;
                    final isReached = user.rating >= div.minTrophies;

                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? div.primaryColor.withValues(alpha: 0.25)
                            : (isReached ? const Color(0xFF1E2A3E) : const Color(0xFF121A28).withValues(alpha: 0.6)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isCurrent
                              ? div.accentColor
                              : (isReached ? const Color(0xFF26354D) : Colors.transparent),
                          width: isCurrent ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isReached ? div.accentColor.withValues(alpha: 0.2) : Colors.white12,
                              border: Border.all(color: isReached ? div.accentColor : Colors.white24),
                            ),
                            child: Center(
                              child: Text(div.icon, style: const TextStyle(fontSize: 18)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      div.name,
                                      style: TextStyle(
                                        color: isReached ? Colors.white : Colors.white54,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: div.primaryColor.withValues(alpha: 0.4),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        div.tierBadge,
                                        style: TextStyle(color: div.accentColor, fontSize: 8, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  div.perks,
                                  style: const TextStyle(color: Color(0xFF00D2D3), fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${div.minTrophies}+ 🏆',
                            style: TextStyle(
                              color: isReached ? const Color(0xFFFFD700) : Colors.white38,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showTournamentModal() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Text('👑 '),
            Text('Tournaments', style: TextStyle(color: Colors.white, fontSize: 17)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Coming soon', style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text(
              'There is no tournament running yet. Until then, rated online games move you up the leaderboard.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)),
            child: const Text('GOT IT', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _claimTimedChest() async {
    if (_claimingChest) return;
    final auth = AuthService();
    final readyAt = auth.currentUser.chestReadyAt();
    if (readyAt != null) {
      _showChestLockedDialog(readyAt);
      return;
    }

    setState(() => _claimingChest = true);
    final result = await auth.claimChest();
    if (!mounted) return;
    setState(() => _claimingChest = false);

    if (!result.claimed) {
      if (result.nextChestAt != null) {
        _showChestLockedDialog(result.nextChestAt!);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? 'The chest could not be opened. Try again.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Text('🎁 '),
            Text('Daily Chest Rewards', style: TextStyle(color: Colors.white, fontSize: 17)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chest opened!', style: TextStyle(color: Color(0xFF2ED573), fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('+${result.coins} Gold Coins 🪙\n+${result.gems} Gems 💎', style: const TextStyle(color: Colors.white, fontSize: 14)),
            const SizedBox(height: 8),
            Text('Your next chest unlocks in ${UserProfile.chestCooldown.inHours} hours.', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
            child: const Text('NICE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showChestLockedDialog(DateTime readyAt) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Text('🔒 '),
            Text('Chest Locked', style: TextStyle(color: Colors.white, fontSize: 17)),
          ],
        ),
        content: Text(
          'Your next free chest opens in ${chestCountdownLabel(readyAt)}.\nCome back then for +${UserProfile.chestCoins} coins and +${UserProfile.chestGems} gems.',
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK', style: TextStyle(color: Color(0xFFFFD700))),
          ),
        ],
      ),
    );
  }

  void _showNewsModal() {
    _markNewsSeen();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('📰 News & Updates', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: const Text(
          '• Online games are always against real people. If nobody is free, you can play the computer instead, and those games are unrated.\n'
          '• Phone sign-in now uses a 6-digit code that works once.\n'
          '• Your coins and purchases are saved to your account.\n'
          '• Rated games need a phone account. Guest games are unrated.',
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('CLOSE', style: TextStyle(color: Color(0xFFFFD700))),
          ),
        ],
      ),
    );
  }

  void _showSettingsModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141A28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('⚙️ Game Options', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            ListTile(
              leading: const Icon(Icons.palette_outlined, color: Color(0xFFFFD700)),
              title: const Text('Board Inventory', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.onSwitchToShop?.call();
              },
            ),
            ListTile(
              leading: const Icon(Icons.refresh, color: Colors.blueAccent),
              title: const Text('Switch / Logout Profile', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.of(ctx).pop();
                AuthService().logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final puzzles = DailyPuzzleService()..ensureLoaded();
    return ListenableBuilder(
      listenable: Listenable.merge([AuthService(), puzzles]),
      builder: (context, _) {
        final user = AuthService().currentUser;
        final division = EloDivision.getDivision(user.rating);
        final screenH = MediaQuery.of(context).size.height;
        final arenaScale = screenH < 680 ? 0.86 : (screenH < 760 ? 0.92 : 1.0);
        final verticalGap = screenH < 700 ? 8.0 : 12.0;

        return Scaffold(
          backgroundColor: const Color(0xFF0A0F1A),
          body: Stack(
            // Fill the whole tab, so the background never stops short of the
            // bottom bar on tall phones.
            fit: StackFit.expand,
            children: [
              // 1. Background Chess Poster Image
              Positioned.fill(
                child: Image.asset(
                  'assets/images/chess_bg.jpg',
                  fit: BoxFit.cover,
                ),
              ),

              // 2. Dark Vignette & Atmospheric Radial Backdrop
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFF090D16).withValues(alpha: 0.82),
                        const Color(0xFF0E1422).withValues(alpha: 0.88),
                        const Color(0xFF070A12).withValues(alpha: 0.94),
                      ],
                    ),
                  ),
                ),
              ),

              // 3. Main Stage Content
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, viewport) {
                    final topPad = screenH < 700 ? 4.0 : 8.0;
                    final bottomPad = screenH < 700 ? 12.0 : 18.0;
                    return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(12, topPad, 12, bottomPad),
                  child: ConstrainedBox(
                    // On tall screens, spread the sections over the full
                    // height so the battle buttons sit just above the bottom bar.
                    constraints: BoxConstraints(
                      minHeight: (viewport.maxHeight - topPad - bottomPad).clamp(0.0, double.infinity),
                    ),
                    child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // SECTION 1: Elo Division Header & Action Bar
                      Row(
                        children: [
                          // Left: Elo Division Pill Card
                          Expanded(
                            child: InkWell(
                              onTap: _showTrophyRoadModal,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF131C2D),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: division.primaryColor.withValues(alpha: 0.7), width: 1.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: division.accentColor.withValues(alpha: 0.15),
                                        border: Border.all(color: division.accentColor, width: 1.5),
                                      ),
                                      child: Center(
                                        child: Text(division.icon, style: const TextStyle(fontSize: 16)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: division.primaryColor.withValues(alpha: 0.3),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              division.tierBadge,
                                              style: TextStyle(
                                                color: division.accentColor,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            division.name,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),

                                    Flexible(
                                      child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: const Color(0xFFFFD700), width: 1),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text('🏆', style: TextStyle(fontSize: 10)),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${user.rating}',
                                            style: const TextStyle(
                                              color: Color(0xFFFFD700),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Right: Action Buttons & Chess Pass Banner. On
                          // narrow phones it shrinks a little so the division
                          // card on the left keeps room for its name.
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: (MediaQuery.sizeOf(context).width * 0.4).clamp(110.0, 160.0),
                            ),
                            child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topRight,
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildMiniRoundButton(Icons.group_outlined, _openFriendsScreen, tooltip: 'Friends'),
                                  const SizedBox(width: 5),
                                  _buildMiniRoundButton(Icons.description_outlined, _showNewsModal, hasBadge: _newsUnread, tooltip: 'News'),
                                  const SizedBox(width: 5),
                                  _buildMiniRoundButton(Icons.menu, _showSettingsModal, tooltip: 'Settings'),
                                ],
                              ),
                              const SizedBox(height: 5),
                              _buildChessPassBanner(),
                            ],
                          ),
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: verticalGap),

                      // SECTION 2: Hero 3D Arena Stage Flanked by Floating Badges
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Left Side Badges
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildSideActionBadge(
                                icon: '★',
                                label: 'Ranks',
                                color: const Color(0xFF45AAF2),
                                onTap: _showTrophyRoadModal,
                              ),
                              const SizedBox(height: 12),
                              _buildSideActionBadge(
                                icon: '👑',
                                label: 'Tourney',
                                color: const Color(0xFFFF9500),
                                onTap: _showTournamentModal,
                              ),
                            ],
                          ),

                          // Center 3D Isometric Chessboard Arena Diorama
                          // The arena is 250dp wide. On narrow phones the
                          // space between the side badges is less than that,
                          // so shrink it to fit instead of overflowing.
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: IsometricArenaWidget(
                                  currentTrophies: user.rating,
                                  maxArenaTrophies: division.maxTrophies,
                                  arenaName: division.name,
                                  scale: arenaScale,
                                ),
                              ),
                            ),
                          ),

                          // Right Side Badges
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildSideActionBadge(
                                icon: user.canClaimChest() ? '🎁' : '🔒',
                                label: chestCountdownLabel(user.chestReadyAt()),
                                color: const Color(0xFFFFD700),
                                onTap: _claimTimedChest,
                              ),
                              const SizedBox(height: 8),
                              _buildSideActionBadge(
                                icon: '🤖',
                                label: 'AI Bot',
                                color: const Color(0xFFFFA502),
                                onTap: _startVsBot,
                              ),
                              const SizedBox(height: 8),
                              _buildSideActionBadge(
                                icon: '👥',
                                label: 'Friends',
                                color: const Color(0xFF2ED573),
                                onTap: _openFriendsScreen,
                              ),
                            ],
                          ),
                        ],
                      ),

                      SizedBox(height: verticalGap),

                      // SECTION 3: Event & Daily Puzzle Card
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131C2D),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFF26354D), width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Expanded, so a long goal shortens
                                    // instead of pushing PLAY NOW off screen.
                                    Expanded(
                                      child: Row(
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Color(0xFF2ED573),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'Daily Puzzle • ${puzzles.todaysPuzzle.goal}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: _openDailyPuzzle,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2ED573),
                                          borderRadius: BorderRadius.circular(12),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFF2ED573).withValues(alpha: 0.4),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        child: const Text(
                                          'PLAY NOW',
                                          style: TextStyle(
                                            color: Colors.black,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Today's puzzle reward: one a day.
                                Row(
                                  children: [
                                    _buildRewardPouchSlot(
                                      reward: puzzles.rewardClaimedToday ? 'Claimed today' : '+150 today',
                                      isClaimed: puzzles.rewardClaimedToday,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Overlapping Golden "EVENT" Pill
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF9500),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFFFD700), width: 1),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFFF9500).withValues(alpha: 0.4),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Text(
                                  'EVENT',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // SECTION 4: Bottom Action Deck (Mode Switcher + BATTLE NOW + Ranked)
                      Row(
                        children: [
                          // 1. Left Mode Switcher Card
                          Expanded(
                            flex: 3,
                            child: InkWell(
                              onTap: _showModeSelectionSheet,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                height: 56,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0xFF2D88FF), Color(0xFF1E5BB5)],
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: const Color(0xFF6BB5FF), width: 1.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF1E5BB5).withValues(alpha: 0.4),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                // FittedBox: the card is a fixed 56dp tall, so
                                // large system text shrinks to fit inside it.
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: Colors.white24,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(_currentMode.icon, style: const TextStyle(fontSize: 11)),
                                        ),
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF00D2D3),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            _currentMode.badge,
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _currentMode.title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ],
                                ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 2. Center Hero 3D Gold Battle Button
                          Expanded(
                            flex: 5,
                            child: ClashButton(
                              text: 'BATTLE NOW',
                              style: ClashButtonStyle.gold,
                              height: 56,
                              fontSize: 16,
                              onPressed: _launchSelectedMode,
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 3. Right Ranked Button: a rated online game
                          Expanded(
                            flex: 3,
                            child: InkWell(
                              onTap: _startRankedMatch,
                              borderRadius: BorderRadius.circular(16),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    height: 56,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0xFFFF4757), Color(0xFFC0392B)],
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: const Color(0xFFFF7675), width: 1.5),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFC0392B).withValues(alpha: 0.4),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text('🏆', style: TextStyle(fontSize: 16)),
                                          SizedBox(height: 2),
                                          Text(
                                            'RANKED',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMiniRoundButton(IconData icon, VoidCallback onTap, {bool hasBadge = false, required String tooltip}) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: const Color(0xFF162132),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF26354D)),
            ),
            child: Icon(icon, color: Colors.white70, size: 17),
          ),
          if (hasBadge)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  /// The player's real level and XP toward the next one.
  Widget _buildChessPassBanner() {
    final user = AuthService().currentUser;
    return Semantics(
      label: 'Level ${user.level}, ${user.currentLevelXp} of ${user.xpForNextLevel} XP',
      excludeSemantics: true,
      child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF162132),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFF9500).withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFFF9500),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${user.level}',
              style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 5),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'LEVEL',
                style: TextStyle(color: Color(0xFFFFD700), fontSize: 9, fontWeight: FontWeight.w900),
              ),
              Text(
                '${user.currentLevelXp} / ${user.xpForNextLevel} XP',
                style: const TextStyle(color: Colors.white60, fontSize: 8.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildSideActionBadge({
    required String icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF141D2B),
              border: Border.all(color: color, width: 2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Center(
              child: Text(icon, style: const TextStyle(fontSize: 18)),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildRewardPouchSlot({required String reward, required bool isClaimed}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isClaimed
              ? const Color(0xFF2ED573).withValues(alpha: 0.15)
              : const Color(0xFF0D1420),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isClaimed ? const Color(0xFF2ED573) : const Color(0xFF26354D),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('💼', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Text(
              reward,
              style: TextStyle(
                color: isClaimed ? const Color(0xFF2ED573) : Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
