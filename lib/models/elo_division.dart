import 'package:flutter/material.dart';

class EloDivision {
  final int id;
  final String name;
  final int minTrophies;
  final int maxTrophies;
  final String icon;
  final String tierBadge;
  final Color primaryColor;
  final Color accentColor;
  final String perks;

  const EloDivision({
    required this.id,
    required this.name,
    required this.minTrophies,
    required this.maxTrophies,
    required this.icon,
    required this.tierBadge,
    required this.primaryColor,
    required this.accentColor,
    required this.perks,
  });

  static const List<EloDivision> all = [
    EloDivision(
      id: 1,
      name: 'Club Hall',
      minTrophies: 0,
      maxTrophies: 400,
      icon: '🏛️',
      tierBadge: 'TIER I',
      primaryColor: Color(0xFF6C5CE7),
      accentColor: Color(0xFFA29BFE),
      perks: 'Basic matchmaking + Daily free gift',
    ),
    EloDivision(
      id: 2,
      name: 'Tactical Pavilion',
      minTrophies: 400,
      maxTrophies: 800,
      icon: '⚔️',
      tierBadge: 'TIER II',
      primaryColor: Color(0xFF00A8FF),
      accentColor: Color(0xFF00D2D3),
      perks: '+10% Bonus battle coins + Custom rooms',
    ),
    EloDivision(
      id: 3,
      name: 'Master’s Salon',
      minTrophies: 800,
      maxTrophies: 1200,
      icon: '🎖️',
      tierBadge: 'TIER III',
      primaryColor: Color(0xFFE056FD),
      accentColor: Color(0xFFFF9FF3),
      perks: 'Blitz tourneys unlocked + Exclusive board cosmetics',
    ),
    EloDivision(
      id: 4,
      name: 'Grandmaster Citadel',
      minTrophies: 1200,
      maxTrophies: 1600,
      icon: '👑',
      tierBadge: 'TIER IV',
      primaryColor: Color(0xFFE1B12C),
      accentColor: Color(0xFFFFD700),
      perks: 'Ranked leaderboard badges + VIP tournament tickets',
    ),
    EloDivision(
      id: 5,
      name: 'Obsidian Sanctuary',
      minTrophies: 1600,
      maxTrophies: 3000,
      icon: '🔮',
      tierBadge: 'LEGEND',
      primaryColor: Color(0xFF2C3A47),
      accentColor: Color(0xFF9B59B6),
      perks: 'Obsidian avatar frame + Top Grandmaster prize pool',
    ),
  ];

  static EloDivision getDivision(int rating) {
    for (final div in all) {
      if (rating >= div.minTrophies && rating < div.maxTrophies) {
        return div;
      }
    }
    return all.last;
  }

  static EloDivision? getNextDivision(int rating) {
    final current = getDivision(rating);
    final idx = all.indexOf(current);
    if (idx < all.length - 1) {
      return all[idx + 1];
    }
    return null;
  }

  static double getProgress(int rating) {
    final current = getDivision(rating);
    final range = current.maxTrophies - current.minTrophies;
    if (range <= 0) return 1.0;
    return ((rating - current.minTrophies) / range).clamp(0.0, 1.0);
  }
}
