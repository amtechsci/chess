import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/chess_piece.dart';
import '../bot/chess_bot.dart';
import '../multiplayer/multiplayer_client.dart';
import '../services/auth_service.dart';
import 'game_screen.dart';

/// How long a quick match looks for a person before offering the computer.
const Duration kQuickMatchOfferBotAfter = Duration(seconds: 25);

/// A bot level a little below the player's rating, for practice games
/// offered when nobody is free to play online.
BotDifficulty practiceDifficultyForRating(int rating) {
  if (rating < 1550) return BotDifficulty.easy;
  return BotDifficulty.medium;
}

class OnlineLobbyScreen extends StatefulWidget {
  final int initialTabIndex;

  /// When set, the lobby starts a quick match on this clock right away
  /// (used by BATTLE NOW). 0 means untimed.
  final int? autoQuickMatchSeconds;

  const OnlineLobbyScreen({
    super.key,
    this.initialTabIndex = 0,
    this.autoQuickMatchSeconds,
  });

  @override
  State<OnlineLobbyScreen> createState() => _OnlineLobbyScreenState();
}

class _OnlineLobbyScreenState extends State<OnlineLobbyScreen>
    with SingleTickerProviderStateMixin {
  final MultiplayerClient _client = MultiplayerClient();
  final TextEditingController _roomCodeCtrl = TextEditingController();

  late TabController _tabController;

  int _selectedTimeControl = 600; // 10 minutes default
  String _selectedColorPref = 'random'; // white, black, random
  bool _isWaitingInRoom = false;
  bool _isSearchingQuickMatch = false;
  bool _gameRouteOpen = false;
  // Set when a quick match has looked for a while with nobody found.
  bool _noOpponentYet = false;
  Timer? _quickMatchTimeout;

  StreamSubscription? _eventSub;

  final List<_TimeControlOption> _timeControls = const [
    _TimeControlOption(seconds: 60, title: '1 min', subtitle: 'Bullet', icon: Icons.flash_on),
    _TimeControlOption(seconds: 180, title: '3 min', subtitle: 'Blitz', icon: Icons.bolt),
    _TimeControlOption(seconds: 300, title: '5 min', subtitle: 'Blitz', icon: Icons.timer),
    _TimeControlOption(seconds: 600, title: '10 min', subtitle: 'Rapid', icon: Icons.hourglass_bottom),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _listenToEvents();
    _client.addListener(_onClientStateChange);
    final auto = widget.autoQuickMatchSeconds;
    if (auto != null) {
      _selectedTimeControl = auto;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleQuickMatch();
      });
    } else {
      // Connect silently in the background
      _client.connect();
    }
  }

  void _onClientStateChange() {
    if (mounted) setState(() {});
  }

  void _listenToEvents() {
    _eventSub = _client.eventStream.listen((event) {
      if (!mounted) return;
      final type = event['type'] as String?;

      if (type == 'room_created') {
        setState(() {
          _isWaitingInRoom = true;
          _isSearchingQuickMatch = false;
        });
      } else if (type == 'game_start') {
        _quickMatchTimeout?.cancel();
        if (_gameRouteOpen) return;
        setState(() {
          _isWaitingInRoom = false;
          _isSearchingQuickMatch = false;
          _noOpponentYet = false;
        });

        final yourColorStr = event['yourColor'] as String?;
        PieceColor myColor;
        if (yourColorStr == 'white') {
          myColor = PieceColor.white;
        } else if (yourColorStr == 'black') {
          myColor = PieceColor.black;
        } else if (_client.myColor != null) {
          myColor = _client.myColor!;
        } else {
          final myName = AuthService().currentUser.name;
          final wName = (event['white'] as String?) ?? '';
          myColor = (myName == wName) ? PieceColor.white : PieceColor.black;
        }
        _client.setMyColor(myColor);

        final whiteName = (event['white'] as String?)?.isNotEmpty == true
            ? (event['white'] as String)
            : 'White Player';
        final blackName = (event['black'] as String?)?.isNotEmpty == true
            ? (event['black'] as String)
            : 'Black Player';

        final timeControl = (event['timeControl'] as num?)?.toInt() ?? 600;

        _gameRouteOpen = true;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (ctx) => GameScreen(
              mode: GameMode.online,
              playerColor: myColor,
              initialTimeSeconds: timeControl,
              multiplayerClient: _client,
              whitePlayerName: whiteName,
              blackPlayerName: blackName,
            ),
          ),
        ).then((_) {
          if (mounted) setState(() => _gameRouteOpen = false);
        });
      } else if (type == 'error') {
        final message = event['message'] as String? ?? 'An error occurred';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        setState(() {
          _isWaitingInRoom = false;
          _isSearchingQuickMatch = false;
        });
      }
    });
  }

  Future<bool> _ensureConnected() async {
    if (_client.isConnected) return true;
    final ok = await _client.connect();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Unable to reach game server. Please check your connection.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Play computer',
            textColor: Colors.white,
            onPressed: _playComputerInstead,
          ),
        ),
      );
    }
    return ok;
  }

  Future<void> _handleQuickMatch() async {
    final connected = await _ensureConnected();
    if (!connected) return;

    setState(() => _isSearchingQuickMatch = true);
    _client.quickMatch(
      timeControl: _selectedTimeControl,
      playerName: AuthService().currentUser.name,
    );

    // Nobody is ever passed off as a person. If no one turns up for a
    // while, say so and offer the computer as an unrated practice game.
    _quickMatchTimeout?.cancel();
    setState(() => _noOpponentYet = false);
    _quickMatchTimeout = Timer(kQuickMatchOfferBotAfter, () {
      if (!mounted || !_isSearchingQuickMatch || _gameRouteOpen) return;
      setState(() => _noOpponentYet = true);
    });
  }

  void _playComputerInstead() {
    _cancelQuickMatch();
    final user = AuthService().currentUser;
    final color = Random().nextBool() ? PieceColor.white : PieceColor.black;
    _gameRouteOpen = true;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => GameScreen(
          mode: GameMode.vsBot,
          playerColor: color,
          botDifficulty: practiceDifficultyForRating(user.rating),
        ),
      ),
    ).then((_) {
      if (mounted) setState(() => _gameRouteOpen = false);
    });
  }

  void _cancelQuickMatch() {
    _quickMatchTimeout?.cancel();
    _client.disconnect();
    _client.connect();
    setState(() {
      _isSearchingQuickMatch = false;
      _noOpponentYet = false;
    });
  }

  Future<void> _handleCreateRoom() async {
    final connected = await _ensureConnected();
    if (!connected) return;

    _client.createRoom(
      timeControl: _selectedTimeControl,
      colorPreference: _selectedColorPref,
      playerName: AuthService().currentUser.name,
    );
  }

  void _cancelRoom() {
    _client.disconnect();
    _client.connect();
    setState(() => _isWaitingInRoom = false);
  }

  Future<void> _handleJoinRoom() async {
    var code = _roomCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a room code'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!code.startsWith('CHESS-')) {
      code = 'CHESS-$code';
    }

    final connected = await _ensureConnected();
    if (!connected) return;

    _client.joinRoom(
      roomCode: code,
      playerName: AuthService().currentUser.name,
    );
  }

  @override
  void dispose() {
    _quickMatchTimeout?.cancel();
    _eventSub?.cancel();
    _client.removeListener(_onClientStateChange);
    _client.dispose();
    _tabController.dispose();
    _roomCodeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFF14181F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E232B),
        elevation: 0,
        title: const Text(
          'Play Online',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
        actions: [
          _buildConnectionPill(),
          const SizedBox(width: 12),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF2ED573),
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(icon: Icon(Icons.bolt, size: 20), text: 'Quick Match'),
            Tab(icon: Icon(Icons.add_circle_outline, size: 20), text: 'Create Room'),
            Tab(icon: Icon(Icons.meeting_room_outlined, size: 20), text: 'Join Room'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Player identity card (read-only, consumer styled)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFF191F28),
              border: Border(bottom: BorderSide(color: Color(0xFF242C38))),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFF2ED573).withValues(alpha: 0.2),
                  child: Text(
                    user.avatar,
                    style: const TextStyle(fontSize: 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2ED573).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'LVL ${user.level}',
                              style: const TextStyle(
                                color: Color(0xFF2ED573),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Rating: ${user.rating}',
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (!AuthService().isLoggedIn)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFF2A2416),
              child: const Text(
                'Guest games are unrated. Sign in with your phone number to play rated games.',
                style: TextStyle(color: Color(0xFFF7B731), fontSize: 12),
              ),
            ),

          // Main Tabs Area
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildQuickMatchTab(),
                _buildCreateRoomTab(),
                _buildJoinRoomTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Connection indicator widget in AppBar
  Widget _buildConnectionPill() {
    Color dotColor;
    String statusText;

    if (_client.isConnecting) {
      dotColor = Colors.orangeAccent;
      statusText = 'Connecting';
    } else if (_client.isConnected) {
      dotColor = const Color(0xFF2ED573);
      statusText = 'Online';
    } else {
      dotColor = Colors.redAccent;
      statusText = 'Offline';
    }

    return InkWell(
      onTap: _client.isConnected ? null : () => _client.connect(),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF14181F),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: dotColor.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: dotColor.withValues(alpha: 0.6),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              statusText,
              style: TextStyle(
                color: dotColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // TAB 1: Quick Match
  Widget _buildQuickMatchTab() {
    if (_isSearchingQuickMatch) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2ED573).withValues(alpha: 0.1),
                  border: Border.all(color: const Color(0xFF2ED573), width: 2),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Color(0xFF2ED573),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Searching for an Opponent...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'You play the next person who picks the same clock',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
              if (_noOpponentYet) ...[
                const SizedBox(height: 20),
                const Text(
                  'Nobody is free on this clock right now. You can keep waiting, '
                  'or play the computer for practice. Games against the computer are unrated.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _playComputerInstead,
                  icon: const Icon(Icons.smart_toy_outlined),
                  label: const Text('Play the computer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF45AAF2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              OutlinedButton.icon(
                onPressed: _cancelQuickMatch,
                icon: const Icon(Icons.close, color: Colors.redAccent),
                label: const Text(
                  'Cancel Search',
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.redAccent),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Select Time Control',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 2.2,
            children: _timeControls.map((opt) {
              final isSelected = _selectedTimeControl == opt.seconds;
              return InkWell(
                onTap: () => setState(() => _selectedTimeControl = opt.seconds),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF23303D) : const Color(0xFF1E232B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF2ED573) : const Color(0xFF2B323D),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        opt.icon,
                        color: isSelected ? const Color(0xFF2ED573) : Colors.white60,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            opt.title,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            opt.subtitle,
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF2ED573) : Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 32),

          // Big Find Opponent CTA
          ElevatedButton(
            onPressed: _handleQuickMatch,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2ED573),
              foregroundColor: const Color(0xFF0F141C),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bolt, size: 24),
                SizedBox(width: 8),
                Text(
                  'Find Opponent',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Center(
            child: Text(
              'Quick match pairs you instantly with an available player',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // TAB 2: Create Room
  Widget _buildCreateRoomTab() {
    if (_isWaitingInRoom) {
      final code = _client.currentRoomCode ?? '';
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E232B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF45AAF2), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF45AAF2).withValues(alpha: 0.15),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Color(0xFF2ED573),
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Game Room Ready',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Share this code with your friend to play together:',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF14181F),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF45AAF2).withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            code,
                            style: const TextStyle(
                              color: Color(0xFF45AAF2),
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(width: 14),
                          IconButton(
                            icon: const Icon(Icons.copy, color: Colors.white70),
                            tooltip: 'Copy Code',
                            onPressed: () {
                              if (code.isNotEmpty) {
                                Clipboard.setData(ClipboardData(text: code));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Room code copied to clipboard!'),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Color(0xFF45AAF2),
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Waiting for opponent to connect...',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    TextButton.icon(
                      onPressed: _cancelRoom,
                      icon: const Icon(Icons.cancel, color: Colors.redAccent, size: 18),
                      label: const Text(
                        'Cancel Room',
                        style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Time Control',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 2.2,
            children: _timeControls.map((opt) {
              final isSelected = _selectedTimeControl == opt.seconds;
              return InkWell(
                onTap: () => setState(() => _selectedTimeControl = opt.seconds),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF23303D) : const Color(0xFF1E232B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF45AAF2) : const Color(0xFF2B323D),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        opt.icon,
                        color: isSelected ? const Color(0xFF45AAF2) : Colors.white60,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            opt.title,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            opt.subtitle,
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF45AAF2) : Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          const Text(
            'Play As',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildColorPrefCard('White', 'white', '♔', const Color(0xFFE0E0E0)),
              const SizedBox(width: 10),
              _buildColorPrefCard('Random', 'random', '🎲', const Color(0xFF45AAF2)),
              const SizedBox(width: 10),
              _buildColorPrefCard('Black', 'black', '♚', const Color(0xFF555555)),
            ],
          ),
          const SizedBox(height: 32),

          ElevatedButton(
            onPressed: _handleCreateRoom,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF45AAF2),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_circle_outline, size: 22),
                SizedBox(width: 8),
                Text(
                  'Create Game Room',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorPrefCard(String label, String value, String iconText, Color accentColor) {
    final isSelected = _selectedColorPref == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedColorPref = value),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF23303D) : const Color(0xFF1E232B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? const Color(0xFF45AAF2) : const Color(0xFF2B323D),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                iconText,
                style: TextStyle(fontSize: 26, color: accentColor),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // TAB 3: Join Room
  Widget _buildJoinRoomTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF1E232B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF2B323D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.key, color: Color(0xFFF7B731), size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Enter Room Code',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Paste the 5-letter room code given by your friend to join their match.',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _roomCodeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    letterSpacing: 3,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    prefixText: 'CHESS-',
                    prefixStyle: const TextStyle(
                      color: Color(0xFFF7B731),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                    hintText: 'XXXXX',
                    hintStyle: const TextStyle(color: Colors.white24, letterSpacing: 3),
                    filled: true,
                    fillColor: const Color(0xFF14181F),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF2B323D)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFF7B731), width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.paste, color: Colors.white54),
                      tooltip: 'Paste from clipboard',
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data != null && data.text != null) {
                          var pasted = data.text!.trim().toUpperCase();
                          if (pasted.startsWith('CHESS-')) {
                            pasted = pasted.substring(6);
                          }
                          setState(() {
                            _roomCodeCtrl.text = pasted;
                          });
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          ElevatedButton(
            onPressed: _handleJoinRoom,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF7B731),
              foregroundColor: const Color(0xFF0F141C),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.login, size: 22),
                SizedBox(width: 8),
                Text(
                  'Join Match',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeControlOption {
  final int seconds;
  final String title;
  final String subtitle;
  final IconData icon;

  const _TimeControlOption({
    required this.seconds,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}
