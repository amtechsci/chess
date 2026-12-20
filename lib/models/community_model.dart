class LeaderboardPlayer {
  final int rank;
  final String id;
  final String name;
  final String avatar;
  final int rating;
  final int wins;
  final String club;
  final String countryFlag;
  final bool isOnline;
  final bool isCurrentUser;

  const LeaderboardPlayer({
    required this.rank,
    required this.id,
    required this.name,
    required this.avatar,
    required this.rating,
    required this.wins,
    required this.club,
    required this.countryFlag,
    this.isOnline = false,
    this.isCurrentUser = false,
  });

  LeaderboardPlayer copyWith({
    int? rank,
    String? id,
    String? name,
    String? avatar,
    int? rating,
    int? wins,
    String? club,
    String? countryFlag,
    bool? isOnline,
    bool? isCurrentUser,
  }) {
    return LeaderboardPlayer(
      rank: rank ?? this.rank,
      id: id ?? this.id,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      rating: rating ?? this.rating,
      wins: wins ?? this.wins,
      club: club ?? this.club,
      countryFlag: countryFlag ?? this.countryFlag,
      isOnline: isOnline ?? this.isOnline,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
    );
  }
}

class ChessClub {
  final String id;
  final String name;
  final String description;
  final String badge;
  int membersCount;
  final int maxMembers;
  final int minRating;
  final int trophies;
  bool isJoined;

  ChessClub({
    required this.id,
    required this.name,
    required this.description,
    required this.badge,
    required this.membersCount,
    this.maxMembers = 50,
    required this.minRating,
    required this.trophies,
    this.isJoined = false,
  });

  ChessClub copyWith({
    String? id,
    String? name,
    String? description,
    String? badge,
    int? membersCount,
    int? maxMembers,
    int? minRating,
    int? trophies,
    bool? isJoined,
  }) {
    return ChessClub(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      badge: badge ?? this.badge,
      membersCount: membersCount ?? this.membersCount,
      maxMembers: maxMembers ?? this.maxMembers,
      minRating: minRating ?? this.minRating,
      trophies: trophies ?? this.trophies,
      isJoined: isJoined ?? this.isJoined,
    );
  }
}
