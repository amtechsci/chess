import 'package:flutter/material.dart';

class BoardThemeData {
  final String id;
  final String name;
  final String description;
  final int price;
  final Color lightSquareColor;
  final Color darkSquareColor;
  final Color selectedSquareColor;
  final Color lastMoveColor;
  final Color checkColor;
  final Color validMoveDotColor;

  const BoardThemeData({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.lightSquareColor,
    required this.darkSquareColor,
    required this.selectedSquareColor,
    required this.lastMoveColor,
    required this.checkColor,
    required this.validMoveDotColor,
  });

  static const emeraldGreen = BoardThemeData(
    id: 'emerald_green',
    name: 'Emerald Green',
    description: 'Tournament standard green and buff',
    price: 0,
    lightSquareColor: Color(0xFFEEEED2),
    darkSquareColor: Color(0xFF769656),
    selectedSquareColor: Color(0x88BACA44),
    lastMoveColor: Color(0x55F5F682),
    checkColor: Color(0x99E74C3C),
    validMoveDotColor: Color(0x55000000),
  );

  static const classicWood = BoardThemeData(
    id: 'classic_wood',
    name: 'Classic Wood',
    description: 'Warm oak and polished mahogany',
    price: 300,
    lightSquareColor: Color(0xFFF0D9B5),
    darkSquareColor: Color(0xFFB58863),
    selectedSquareColor: Color(0x887FA650),
    lastMoveColor: Color(0x55CED26B),
    checkColor: Color(0x99E74C3C),
    validMoveDotColor: Color(0x66526E2D),
  );

  static const modernSlate = BoardThemeData(
    id: 'modern_slate',
    name: 'Modern Slate',
    description: 'Cool contemporary slate and arctic white',
    price: 600,
    lightSquareColor: Color(0xFFDCE2E6),
    darkSquareColor: Color(0xFF4B6584),
    selectedSquareColor: Color(0x8845AAF2),
    lastMoveColor: Color(0x552BCBBA),
    checkColor: Color(0x99EB3B5A),
    validMoveDotColor: Color(0x5520BF6B),
  );

  static const midnightDark = BoardThemeData(
    id: 'midnight_dark',
    name: 'Midnight Dark',
    description: 'Stealth charcoal with amber gold highlights',
    price: 1000,
    lightSquareColor: Color(0xFF384351),
    darkSquareColor: Color(0xFF1E272E),
    selectedSquareColor: Color(0x88F7B731),
    lastMoveColor: Color(0x66FA8231),
    checkColor: Color(0xAAFC5C65),
    validMoveDotColor: Color(0x77FED330),
  );

  static const royalMarble = BoardThemeData(
    id: 'royal_marble',
    name: 'Royal Marble',
    description: 'Majestic ivory and polished imperial obsidian',
    price: 1800,
    lightSquareColor: Color(0xFFF1F2F6),
    darkSquareColor: Color(0xFF57606F),
    selectedSquareColor: Color(0x88FFA502),
    lastMoveColor: Color(0x5570A1FF),
    checkColor: Color(0x99FF4757),
    validMoveDotColor: Color(0x552F3542),
  );

  static const cyberNeon = BoardThemeData(
    id: 'cyber_neon',
    name: 'Cyber Neon',
    description: 'Electric synth cyan and glowing magenta',
    price: 3000,
    lightSquareColor: Color(0xFF1E3799),
    darkSquareColor: Color(0xFF0C2461),
    selectedSquareColor: Color(0x8800D2D3),
    lastMoveColor: Color(0x55FF9FF3),
    checkColor: Color(0xAAFF3838),
    validMoveDotColor: Color(0x7700D2D3),
  );

  static const List<BoardThemeData> allThemes = [
    emeraldGreen,
    classicWood,
    modernSlate,
    midnightDark,
    royalMarble,
    cyberNeon,
  ];

  static BoardThemeData findById(String? id) {
    if (id == null) return emeraldGreen;
    return allThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => emeraldGreen,
    );
  }
}
