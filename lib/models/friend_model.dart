import 'elo_division.dart';

enum FriendStatus {
  online('Online', '🟢'),
  inMatch('In Match', '⚔️'),
  offline('Offline', '⚪');

  final String label;
  final String icon;
  const FriendStatus(this.label, this.icon);
}

class Friend {
  final String id;
  final String name;
  final String avatar;
  final int rating;
  final FriendStatus status;
  final String activityNote;
  final bool isFavorite;

  const Friend({
    required this.id,
    required this.name,
    required this.avatar,
    required this.rating,
    required this.status,
    this.activityNote = '',
    this.isFavorite = false,
  });

  String get divisionName => EloDivision.getDivision(rating).name;
  String get tierBadge => EloDivision.getDivision(rating).tierBadge;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatar': avatar,
        'rating': rating,
        'status': status.name,
        'activityNote': activityNote,
        'isFavorite': isFavorite,
      };

  factory Friend.fromJson(Map<String, dynamic> json) {
    FriendStatus parseStatus(String? val) {
      switch (val) {
        case 'online':
          return FriendStatus.online;
        case 'inMatch':
          return FriendStatus.inMatch;
        default:
          return FriendStatus.offline;
      }
    }

    return Friend(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Player',
      avatar: json['avatar'] ?? '♟️',
      rating: json['rating'] ?? 1200,
      status: parseStatus(json['status']),
      activityNote: json['activityNote'] ?? '',
      isFavorite: json['isFavorite'] ?? false,
    );
  }
}
