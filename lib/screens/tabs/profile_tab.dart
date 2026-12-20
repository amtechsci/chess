import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/elo_division.dart';
import '../../services/audio_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/buttons/clash_button.dart';
import '../login_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final AuthService _auth = AuthService();
  final AudioService _audio = AudioService();
  bool _hapticsEnabled = true;

  final List<String> _avatarOptions = const [
    '♚', '♛', '♞', '♝', '♜', '♟', '🦁', '🐉', '🦅', '👑', '🐺', '⚡'
  ];

  void _showEditNameDialog() {
    final user = _auth.currentUser;
    final ctrl = TextEditingController(text: user.name);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Player Nickname', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            hintText: 'Enter name',
            filled: true,
            fillColor: const Color(0xFF090D15),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                _auth.updateProfile(name: ctrl.text.trim());
                setState(() {});
              }
              Navigator.of(ctx).pop();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
            child: const Text('Save', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAvatarPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141A28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose Champion Avatar',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: _avatarOptions.map((av) {
                  final isSel = _auth.currentUser.avatar == av;
                  return InkWell(
                    onTap: () {
                      _auth.updateProfile(avatar: av);
                      setState(() {});
                      Navigator.of(ctx).pop();
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFF24364F) : const Color(0xFF0D121D),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSel ? const Color(0xFF2ED573) : const Color(0xFF233044),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(av, style: const TextStyle(fontSize: 26)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showRulesGuide() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141A28),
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
                  const Row(
                    children: [
                      Text('📜 ', style: TextStyle(fontSize: 22)),
                      Text(
                        'FIDE Chess Rules Guide',
                        style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildRuleSection('Core Rules & Movement', [
                    'The goal of chess is to checkmate the opponent King, where the King is under immediate attack and has no legal move to escape.',
                    'White always moves first, followed by Black alternately.',
                    'A piece cannot jump over other pieces, except for the Knight.',
                  ]),
                  _buildRuleSection('Special Rules Supported', [
                    'Castling (Kingside & Queenside): King moves two squares toward rook; neither piece may have moved, and squares traversed must not be under attack.',
                    'En Passant: A pawn moving two squares can be captured diagonally by an enemy pawn on the adjacent file immediately on the next move.',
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
        Text(title, style: const TextStyle(color: Color(0xFF2ED573), fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...rules.map(
          (r) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• ', style: TextStyle(color: Color(0xFFFFD700), fontSize: 16)),
                Expanded(child: Text(r, style: const TextStyle(color: Colors.white70, fontSize: 13))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log Out / Switch Account', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you sure you want to log out? You will return to the Welcome Onboarding Gateway.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _auth.logout();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF3B30)),
            child: const Text('Log Out', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final user = _auth.currentUser;

        return Scaffold(
          backgroundColor: const Color(0xFF0C101A),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Identity Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131926),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFF263348), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      // Avatar & Edit Pencil
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: _showAvatarPicker,
                            child: Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF1E283C),
                                border: Border.all(color: const Color(0xFFFFD700), width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF9500).withValues(alpha: 0.3),
                                    blurRadius: 14,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(user.avatar, style: const TextStyle(fontSize: 42)),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: _showAvatarPicker,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF2ED573),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.edit, size: 13, color: Colors.black),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Name + Edit Button
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            user.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: _showEditNameDialog,
                            child: const Icon(Icons.edit_outlined, color: Colors.white54, size: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: EloDivision.getDivision(user.rating).primaryColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: EloDivision.getDivision(user.rating).accentColor.withValues(alpha: 0.6)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(EloDivision.getDivision(user.rating).icon, style: const TextStyle(fontSize: 10)),
                                const SizedBox(width: 4),
                                Text(
                                  EloDivision.getDivision(user.rating).name,
                                  style: TextStyle(
                                    color: EloDivision.getDivision(user.rating).accentColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              user.rankTitle,
                              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                            ),
                          ),
                        ],
                      ),
                      if (user.phoneNumber.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(user.phoneNumber, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Level Progress Bar
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131926),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF243044)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD700),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'LVL ${user.level}',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Experience Level',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${user.currentLevelXp} / ${user.xpForNextLevel} XP',
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: user.levelProgress,
                          minHeight: 8,
                          backgroundColor: const Color(0xFF090D15),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2ED573)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Rating Trend Line Chart
                _buildRatingHistoryCard(user.eloHistory, user.rating),
                const SizedBox(height: 14),

                // Career Battle Stats Grid
                Row(
                  children: [
                    _buildStatBox('Rating ELO', '${user.rating}', '🏆', const Color(0xFF45AAF2)),
                    const SizedBox(width: 10),
                    _buildStatBox('Win Rate', '${user.winRate.toStringAsFixed(1)}%', '📊', const Color(0xFF2ED573)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildStatBox('Total Battles', '${user.totalGames}', '⚔️', const Color(0xFFFFD700)),
                    const SizedBox(width: 10),
                    _buildStatBox('Win Streak', '${user.currentStreak} 🔥', '🔥', Colors.orangeAccent),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildMiniStat('Wins', '${user.wins}', const Color(0xFF2ED573)),
                    const SizedBox(width: 8),
                    _buildMiniStat('Losses', '${user.losses}', Colors.redAccent),
                    const SizedBox(width: 8),
                    _buildMiniStat('Draws', '${user.draws}', Colors.amberAccent),
                    const SizedBox(width: 8),
                    _buildMiniStat('Puzzles', '${user.puzzlesSolved}', const Color(0xFF00D2D3)),
                  ],
                ),
                const SizedBox(height: 20),

                // Settings & Toggles Card
                const Text(
                  '⚙️ SETTINGS & PREFERENCES',
                  style: TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),

                Material(
                  color: const Color(0xFF131926),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF243044)),
                    ),
                    child: Column(
                      children: [
                        // Sound FX Toggle
                        SwitchListTile(
                          value: _audio.soundEnabled,
                          activeThumbColor: const Color(0xFF2ED573),
                          title: const Text('Sound FX', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                          subtitle: const Text('Move, capture and victory synthesized sounds', style: TextStyle(color: Colors.white54, fontSize: 11)),
                          secondary: const Icon(Icons.volume_up, color: Color(0xFF2ED573)),
                          onChanged: (val) {
                            setState(() => _audio.toggleSound());
                          },
                        ),
                        const Divider(color: Color(0xFF222C3E), height: 1),

                        // Haptics Toggle
                        SwitchListTile(
                          value: _hapticsEnabled,
                          activeThumbColor: const Color(0xFF2ED573),
                          title: const Text('Haptic Feedback', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                          subtitle: const Text('Vibrations on moves and checks', style: TextStyle(color: Colors.white54, fontSize: 11)),
                          secondary: const Icon(Icons.vibration, color: Color(0xFF45AAF2)),
                          onChanged: (val) {
                            setState(() => _hapticsEnabled = val);
                          },
                        ),
                        const Divider(color: Color(0xFF222C3E), height: 1),

                        // Rules Guide
                        ListTile(
                          leading: const Icon(Icons.menu_book_outlined, color: Color(0xFFFFD700)),
                          title: const Text('FIDE Chess Rules Guide', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                          subtitle: const Text('Castling, en passant, promotion & draws', style: TextStyle(color: Colors.white54, fontSize: 11)),
                          trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 14),
                          onTap: _showRulesGuide,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Account Controls
                if (user.isGuest) ...[
                  ClashButton(
                    text: 'LINK MOBILE NUMBER',
                    subtitle: 'Save progress across devices (Demo OTP 1234)',
                    style: ClashButtonStyle.green,
                    height: 48,
                    onPressed: () async {
                      final loggedIn = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => const LoginScreen(),
                      );
                      if (loggedIn == true) setState(() {});
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                ClashButton(
                  text: 'LOG OUT / SWITCH ACCOUNT',
                  style: ClashButtonStyle.ruby,
                  height: 46,
                  onPressed: _confirmLogout,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRatingHistoryCard(List<int> history, int currentRating) {
    final peak = history.fold(currentRating, (prev, curr) => max(prev, curr));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131926),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF243044)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Text('📈 ', style: TextStyle(fontSize: 16)),
                  Text(
                    'Rating (ELO) Trend',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Peak: $peak',
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 80,
            width: double.infinity,
            child: CustomPaint(
              painter: _EloSparklinePainter(history: history),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(String label, String value, String icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF131926),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF243044)),
        ),
        child: Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF131926),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF243044)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 1),
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _EloSparklinePainter extends CustomPainter {
  final List<int> history;

  _EloSparklinePainter({required this.history});

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) return;

    final minVal = history.reduce(min);
    final maxVal = history.reduce(max);
    final range = max(1, maxVal - minVal);

    final linePaint = Paint()
      ..color = const Color(0xFF00D2D3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.fill;

    final path = Path();
    final points = <Offset>[];

    for (int i = 0; i < history.length; i++) {
      final double x = history.length == 1
          ? size.width / 2
          : (i / (history.length - 1)) * (size.width - 16) + 8;
      final double normalized = (history[i] - minVal) / range;
      final double y = size.height - 12 - (normalized * (size.height - 24));
      points.add(Offset(x, y));

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    // Draw path line
    canvas.drawPath(path, linePaint);

    // Draw points
    for (final pt in points) {
      canvas.drawCircle(pt, 3.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EloSparklinePainter oldDelegate) => true;
}
