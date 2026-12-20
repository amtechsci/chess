import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/elo_division.dart';
import '../models/friend_model.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import 'game_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final FriendsService _friendsService = FriendsService();
  final TextEditingController _searchCtrl = TextEditingController();
  int _activeFilter = 0; // 0: Online, 1: All Friends

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _addFriendDialog() {
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Text('👥 '),
            Text('Add New Friend', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter friend\'s player handle or unique ID to add them to your friends list.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'e.g. RoyalKnight_742',
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF0D1420),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isNotEmpty) {
                final success = await _friendsService.addFriend(name: name, rating: 1200 + Random().nextInt(300));
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(success ? 'Added $name to friends!' : 'Player already in your friends list!'),
                      backgroundColor: success ? const Color(0xFF2ED573) : const Color(0xFFFF4757),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)),
            child: const Text('ADD FRIEND', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _challengeFriend(Friend friend) {
    final roomCode = 'ROOM-${1000 + Random().nextInt(9000)}';
    final myName = AuthService().currentUser.name;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Text(friend.avatar),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Challenge ${friend.name}',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1420),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF26354D)),
              ),
              child: Column(
                children: [
                  const Text('FRIENDLY MATCH ROOM CODE', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 0.8)),
                  const SizedBox(height: 6),
                  Text(
                    roomCode,
                    style: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'A friendly battle room has been generated. When you start, your friend will receive the invite!',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: roomCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Room code $roomCode copied to clipboard!'), backgroundColor: const Color(0xFF45AAF2)),
              );
            },
            child: const Text('COPY CODE', style: TextStyle(color: Color(0xFF45AAF2))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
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
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
            child: const Text('START BATTLE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _createCustomRoomDialog() {
    final myName = AuthService().currentUser.name;
    final roomCode = 'ROOM-${1000 + Random().nextInt(9000)}';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Create Battle Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Share this code with your friend to connect and play:', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF090D16),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD700)),
              ),
              child: Center(
                child: Text(
                  roomCode,
                  style: const TextStyle(color: Color(0xFFFFD700), fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 2),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: roomCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Room Code Copied!'), backgroundColor: Color(0xFF45AAF2)),
              );
            },
            child: const Text('COPY', style: TextStyle(color: Color(0xFF45AAF2))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (c) => GameScreen(
                    mode: GameMode.online,
                    initialTimeSeconds: 600,
                    whitePlayerName: myName,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
            child: const Text('ENTER ROOM', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _joinRoomDialog() {
    final codeCtrl = TextEditingController();
    final myName = AuthService().currentUser.name;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141A28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Join Battle Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Enter the 4-8 digit room code provided by your friend:', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              autofocus: true,
              style: const TextStyle(color: Colors.white, letterSpacing: 2, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                hintText: 'e.g. ROOM-5821',
                hintStyle: const TextStyle(color: Colors.white38, letterSpacing: 1),
                filled: true,
                fillColor: const Color(0xFF090D16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (codeCtrl.text.trim().isNotEmpty) {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (c) => GameScreen(
                      mode: GameMode.online,
                      initialTimeSeconds: 600,
                      blackPlayerName: myName,
                    ),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF45AAF2)),
            child: const Text('JOIN MATCH', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _friendsService,
      builder: (context, _) {
        final onlineList = _friendsService.activeFriends;
        final allList = _friendsService.allFriends;
        final displayList = _activeFilter == 0 ? onlineList : allList;

        return Scaffold(
          backgroundColor: const Color(0xFF090D16),
          appBar: AppBar(
            backgroundColor: const Color(0xFF101622),
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: const Row(
              children: [
                Text('👥 ', style: TextStyle(fontSize: 18)),
                Text(
                  'ONLINE FRIENDS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.person_add_alt_1, color: Color(0xFFFFD700)),
                tooltip: 'Add Friend',
                onPressed: _addFriendDialog,
              ),
            ],
          ),
          body: Column(
            children: [
              // Quick Actions Bar: Create Room & Join Room
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                color: const Color(0xFF131C2D),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _createCustomRoomDialog,
                        icon: const Icon(Icons.add_circle_outline, size: 16, color: Colors.black),
                        label: const Text('CREATE ROOM', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFD700),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _joinRoomDialog,
                        icon: const Icon(Icons.login, size: 16, color: Color(0xFF45AAF2)),
                        label: const Text('ENTER CODE', style: TextStyle(color: Color(0xFF45AAF2), fontSize: 11, fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF45AAF2), width: 1.5),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Filter Tabs (Online vs All)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: const Color(0xFF0F1624),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildFilterPill(
                        index: 0,
                        title: 'Online (${onlineList.length})',
                        icon: '🟢',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildFilterPill(
                        index: 1,
                        title: 'All Friends (${allList.length})',
                        icon: '👥',
                      ),
                    ),
                  ],
                ),
              ),

              // Friends List View
              Expanded(
                child: displayList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('👥', style: TextStyle(fontSize: 48)),
                            const SizedBox(height: 12),
                            Text(
                              _activeFilter == 0 ? 'No friends currently online' : 'No friends added yet',
                              style: const TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Add your friends by handle to challenge them anytime!',
                              style: TextStyle(color: Colors.white38, fontSize: 12),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _addFriendDialog,
                              icon: const Icon(Icons.person_add, color: Colors.black, size: 16),
                              label: const Text('ADD FRIEND', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700)),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: displayList.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final friend = displayList[index];
                          return _buildFriendCard(friend);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterPill({required int index, required String title, required String icon}) {
    final isSelected = _activeFilter == index;
    return InkWell(
      onTap: () => setState(() => _activeFilter = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF26354D) : const Color(0xFF131A26),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFFFFD700) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white60,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendCard(Friend friend) {
    final div = EloDivision.getDivision(friend.rating);
    final isOnline = friend.status != FriendStatus.offline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131C2D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isOnline ? const Color(0xFF26354D) : const Color(0xFF1A2332),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar with Status Badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1A2538),
                  border: Border.all(color: div.accentColor, width: 2),
                ),
                child: Center(
                  child: Text(friend.avatar, style: const TextStyle(fontSize: 22)),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: friend.status == FriendStatus.online
                        ? const Color(0xFF2ED573)
                        : friend.status == FriendStatus.inMatch
                            ? const Color(0xFFFF9500)
                            : Colors.grey,
                    border: Border.all(color: const Color(0xFF131C2D), width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),

          // Friend Info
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
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: div.primaryColor.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        div.tierBadge,
                        style: TextStyle(
                          color: div.accentColor,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      '${div.name} • 🏆 ${friend.rating}',
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
                if (friend.activityNote.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    friend.activityNote,
                    style: TextStyle(
                      color: friend.status == FriendStatus.online
                          ? const Color(0xFF2ED573)
                          : friend.status == FriendStatus.inMatch
                              ? const Color(0xFFFF9500)
                              : Colors.white38,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Action Button: PLAY / CHALLENGE
          if (isOnline)
            ElevatedButton(
              onPressed: () => _challengeFriend(friend),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2ED573),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 3,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('⚔️ ', style: TextStyle(fontSize: 11)),
                  Text(
                    'PLAY',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white38, size: 20),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  backgroundColor: const Color(0xFF141A28),
                  builder: (ctx) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.delete_outline, color: Color(0xFFFF4757)),
                          title: Text('Remove ${friend.name}', style: const TextStyle(color: Color(0xFFFF4757))),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _friendsService.removeFriend(friend.id);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
