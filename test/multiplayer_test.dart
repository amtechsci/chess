import 'package:flutter_test/flutter_test.dart';
import 'package:chess_app/multiplayer/multiplayer_client.dart';
import 'package:chess_app/engine/chess_piece.dart';

void main() {
  group('MultiplayerClient Tests', () {
    test('Initial state has no assigned color and not connected', () {
      final client = MultiplayerClient();
      expect(client.isConnected, false);
      expect(client.myColor, isNull);
      expect(client.currentRoomCode, isNull);
    });

    test('joinRoom and quickMatch do not prematurely assume Black or White', () {
      final client = MultiplayerClient();
      client.setMyColor(PieceColor.black);
      expect(client.myColor, PieceColor.black);

      // joinRoom should clear myColor until server dictates yourColor
      client.joinRoom(roomCode: 'CHESS-TEST1', playerName: 'Player B');
      expect(client.myColor, isNull);

      client.setMyColor(PieceColor.white);
      expect(client.myColor, PieceColor.white);

      // quickMatch should clear myColor until server dictates yourColor
      client.quickMatch(timeControl: 600, playerName: 'Player A');
      expect(client.myColor, isNull);
    });
  });
}
