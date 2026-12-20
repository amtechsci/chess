import '../engine/chess_piece.dart';

enum MultiplayerEventType {
  connected,
  roomCreated,
  gameStart,
  moveMade,
  drawOffered,
  drawDeclined,
  gameOver,
  opponentDisconnected,
  error,
}

class MultiplayerGameStartEvent {
  final String roomCode;
  final String whitePlayer;
  final String blackPlayer;
  final int timeControl;
  final int whiteTime;
  final int blackTime;
  final PieceColor myColor;

  MultiplayerGameStartEvent({
    required this.roomCode,
    required this.whitePlayer,
    required this.blackPlayer,
    required this.timeControl,
    required this.whiteTime,
    required this.blackTime,
    required this.myColor,
  });
}

class MultiplayerMoveEvent {
  final String from;
  final String to;
  final String? promotion;
  final String? san;
  final String? uci;
  final PieceColor turn;
  final int whiteTime;
  final int blackTime;

  MultiplayerMoveEvent({
    required this.from,
    required this.to,
    this.promotion,
    this.san,
    this.uci,
    required this.turn,
    required this.whiteTime,
    required this.blackTime,
  });
}

class MultiplayerGameOverEvent {
  final String reason;
  final PieceColor? winner;

  MultiplayerGameOverEvent({
    required this.reason,
    this.winner,
  });
}
