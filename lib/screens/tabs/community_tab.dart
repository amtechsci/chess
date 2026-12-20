import 'package:flutter/material.dart';
import '../../models/community_model.dart';
import '../../models/elo_division.dart';
import '../../models/friend_model.dart';
import '../../services/auth_service.dart';
import '../../services/community_service.dart';
import '../../services/friends_service.dart';
import '../../widgets/buttons/clash_button.dart';
import '../friends_screen.dart';
import '../game_screen.dart';

class CommunityTab extends StatefulWidget {
  const CommunityTab({super.key});

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  final CommunityService _commService = CommunityService();
  final FriendsService _friendsService = FriendsService();
  int _activeSubTab = 0; // 0: Global, 1: Regional, 2: Clubs, 3: Friends

  void _showCreateClubDialog() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedBadge = '🦁';
    int minRating = 1200;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF141A28),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text(
                'Create New Chess Club',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Club Name',
                        labelStyle: const TextStyle(color: Colors.white60),
                        filled: true,
                        fillColor: const Color(0xFF0A0F18),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Club Motto',
                        labelStyle: const TextStyle(color: Colors.white60),
                        filled: true,
                        fillColor: const Color(0xFF0A0F18),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Select Insignia', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: ['🦁', '👑', '⚡', '⚔️', '🛡️'].map((badge) {
                        final isSel = selectedBadge == badge;
                        return GestureDetector(
                          onTap: () => setDialogState(() => selectedBadge = badge),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSel ? const Color(0xFFFF9500).withValues(alpha: 0.2) : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSel ? const Color(0xFFFFD700) : Colors.white12,
                                width: isSel ? 2 : 1,
                              ),
                            ),
                            child: Text(badge, style: const TextStyle(fontSize: 24)),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text('Creation Cost: 🪙 500 Coins', style: TextStyle(color: Color(0xFFFFD700), fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final ok = await _commService.createClub(
                      name: nameCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      badge: selectedBadge,
                      minRating: minRating,
                    );
                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      if (ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Club created successfully!'),
                            backgroundColor: Color(0xFF2ED573),
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Not enough coins! Need 500 coins to create club.'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
                  child: const Text('Create (500 🪙)', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_commService, AuthService(), _friendsService]),
      builder: (context, _) {
        final players = _commService.globalLeaderboard;
        final clubs = _commService.clubs;
        final user = AuthService().currentUser;
        final div = EloDivision.getDivision(user.rating);

        return Scaffold(
          backgroundColor: const Color(0xFF0C101A),
          body: Column(
            children: [
              // SubTab Switcher
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                color: const Color(0xFF101624),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSubTabPill(0, 'Global', '🌍'),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildSubTabPill(1, 'Regional', '🇮🇳'),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildSubTabPill(2, 'Clubs', '🛡️'),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _buildSubTabPill(3, 'Friends', '👥'),
                    ),
                  ],
                ),
              ),

              // Live Community Stats Ticker
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: const Color(0xFF151C2C),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('● ', style: TextStyle(color: Color(0xFF2ED573), fontSize: 12)),
                        Text(
                          '${_commService.onlinePlayersCount} Online',
                          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Text(
                      '${_commService.gamesPlayedToday} Battles Today',
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    Text(
                      '${_commService.puzzlesSolvedToday} Puzzles Solved',
                      style: const TextStyle(color: Color(0xFF00D2D3), fontSize: 11),
                    ),
                  ],
                ),
              ),

              // SubTab Body
              Expanded(
                child: _activeSubTab == 3
                    ? _buildFriendsView()
                    : (_activeSubTab == 2
                        ? _buildClubsView(clubs)
                        : _buildLeaderboardView(players, isRegional: _activeSubTab == 1)),
              ),

              // Sticky Floating User Rank Strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xFF161E2E),
                  border: Border(top: BorderSide(color: Color(0xFF28364C), width: 1.5)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFFD700), width: 1),
                      ),
                      child: const Text(
                        '#42',
                        style: TextStyle(
                          color: Color(0xFFFFD700),
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      user.avatar,
                      style: const TextStyle(fontSize: 22),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                user.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: div.primaryColor.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  div.tierBadge,
                                  style: TextStyle(color: div.accentColor, fontSize: 8, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${div.name} • Top 12% Worldwide',
                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0F18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF45AAF2).withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          const Text('🏆 ', style: TextStyle(fontSize: 11)),
                          Text(
                            '${user.rating}',
                            style: const TextStyle(
                              color: Color(0xFF45AAF2),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSubTabPill(int index, String title, String icon) {
    final isSelected = _activeSubTab == index;
    return GestureDetector(
      onTap: () => setState(() => _activeSubTab = index),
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
            Text(icon, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white70,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaderboardView(List<LeaderboardPlayer> allPlayers, {bool isRegional = false}) {
    final players = isRegional
        ? allPlayers.where((p) => p.countryFlag == '🇮🇳' || p.countryFlag == '🇺🇸').toList()
        : allPlayers;

    final top3 = players.length >= 3 ? players.sublist(0, 3) : players;
    final remaining = players.length > 3 ? players.sublist(3) : <LeaderboardPlayer>[];

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 14),
      children: [
        // Top 3 Podium
        if (top3.length >= 3)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildPodium(top3[0], top3[1], top3[2]),
          ),
        const SizedBox(height: 16),

        // Ranks 4-20
        ...remaining.map((p) => _buildPlayerRankTile(p)),
      ],
    );
  }

  Widget _buildPodium(LeaderboardPlayer p1, LeaderboardPlayer p2, LeaderboardPlayer p3) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1C273C), Color(0xFF111724)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2A3A54), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2nd Place (Left)
          Expanded(child: _buildPodiumColumn(p2, 2, 90, const Color(0xFFC0C0C0), '🥈')),
          // 1st Place (Center - Highest)
          Expanded(child: _buildPodiumColumn(p1, 1, 115, const Color(0xFFFFD700), '👑')),
          // 3rd Place (Right)
          Expanded(child: _buildPodiumColumn(p3, 3, 75, const Color(0xFFCD7F32), '🥉')),
        ],
      ),
    );
  }

  Widget _buildPodiumColumn(
    LeaderboardPlayer player,
    int rank,
    double height,
    Color medalColor,
    String crown,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(crown, style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 2),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF222F46),
            border: Border.all(color: medalColor, width: 2),
          ),
          child: Center(
            child: Text(player.avatar, style: const TextStyle(fontSize: 24)),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          player.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          '${player.rating} ELO',
          style: TextStyle(
            color: medalColor,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: height,
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                medalColor.withValues(alpha: 0.35),
                medalColor.withValues(alpha: 0.1),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            border: Border.all(color: medalColor.withValues(alpha: 0.5)),
          ),
          child: Center(
            child: Text(
              '#$rank',
              style: TextStyle(
                color: medalColor,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerRankTile(LeaderboardPlayer player) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF131926),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF222E42)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '#${player.rank}',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Text(player.avatar, style: const TextStyle(fontSize: 22)),
              if (player.isOnline)
                Positioned(
                  bottom: -1,
                  right: -1,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF2ED573),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      player.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(player.countryFlag, style: const TextStyle(fontSize: 12)),
                  ],
                ),
                Text(
                  player.club,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF090E16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Text('⭐ ', style: TextStyle(fontSize: 10)),
                Text(
                  '${player.rating}',
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClubsView(List<ChessClub> clubs) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'ACTIVE CHESS CLUBS',
              style: TextStyle(
                color: Color(0xFFFFD700),
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            ElevatedButton.icon(
              onPressed: _showCreateClubDialog,
              icon: const Icon(Icons.add, size: 16, color: Colors.black),
              label: const Text('Create Club', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2ED573),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        ...clubs.map((club) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF131926),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: club.isJoined
                    ? const Color(0xFF2ED573)
                    : const Color(0xFF243044),
                width: club.isJoined ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C273C),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
                  ),
                  child: Center(
                    child: Text(club.badge, style: const TextStyle(fontSize: 26)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            club.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (club.isJoined) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2ED573).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'MEMBER',
                                style: TextStyle(
                                  color: Color(0xFF2ED573),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        club.description,
                        style: const TextStyle(color: Colors.white60, fontSize: 11),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '👥 ${club.membersCount}/${club.maxMembers}',
                            style: const TextStyle(color: Colors.white38, fontSize: 10),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '🏆 ${club.trophies}',
                            style: const TextStyle(color: Color(0xFFFFD700), fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 86,
                  child: club.isJoined
                      ? ClashButton(
                          text: 'LEAVE',
                          style: ClashButtonStyle.ruby,
                          height: 36,
                          fontSize: 11,
                          onPressed: () => _commService.leaveClub(),
                        )
                      : ClashButton(
                          text: 'JOIN',
                          style: ClashButtonStyle.blue,
                          height: 36,
                          fontSize: 11,
                          onPressed: () => _commService.joinClub(club.id),
                        ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFriendsView() {
    final friends = _friendsService.allFriends;
    final onlineCount = _friendsService.onlineFriends.length;
    final myName = AuthService().currentUser.name;

    return Column(
      children: [
        // Friends Action Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: const Color(0xFF131C2D),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text('● ', style: TextStyle(color: Color(0xFF2ED573), fontSize: 11)),
                  Text(
                    '$onlineCount Friends Online',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (c) => const FriendsScreen()),
                  );
                },
                icon: const Icon(Icons.person_add_alt_1, size: 14, color: Colors.black),
                label: const Text('ADD / MANAGE', style: TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD700),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),

        // Friends List
        Expanded(
          child: friends.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('👥', style: TextStyle(fontSize: 40)),
                      const SizedBox(height: 10),
                      const Text(
                        'No Friends Added Yet',
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Add friends by name to play custom matches anytime!',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (c) => const FriendsScreen()),
                          );
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)),
                        child: const Text('MANAGE FRIENDS', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  itemCount: friends.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final friend = friends[idx];
                    final div = EloDivision.getDivision(friend.rating);
                    final isOnline = friend.status != FriendStatus.offline;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131C2D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isOnline ? const Color(0xFF26354D) : const Color(0xFF1A2332),
                        ),
                      ),
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF1A2538),
                                  border: Border.all(color: div.accentColor, width: 1.5),
                                ),
                                child: Center(
                                  child: Text(friend.avatar, style: const TextStyle(fontSize: 18)),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: friend.status == FriendStatus.online
                                        ? const Color(0xFF2ED573)
                                        : friend.status == FriendStatus.inMatch
                                            ? const Color(0xFFFF9500)
                                            : Colors.grey,
                                    border: Border.all(color: const Color(0xFF131C2D), width: 1.5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        friend.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: div.primaryColor.withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        div.tierBadge,
                                        style: TextStyle(
                                          color: div.accentColor,
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${div.name} • 🏆 ${friend.rating}',
                                  style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isOnline)
                            ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (c) => GameScreen(
                                      mode: GameMode.online,
                                      initialTimeSeconds: 300,
                                      whitePlayerName: myName,
                                      blackPlayerName: friend.name,
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2ED573),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('⚔️ ', style: TextStyle(fontSize: 10)),
                                  Text(
                                    'PLAY',
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Text(
                              friend.activityNote.isNotEmpty ? friend.activityNote : 'Offline',
                              style: const TextStyle(color: Colors.white38, fontSize: 10),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
