import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../engine/chess_piece.dart';
import '../services/auth_service.dart';

const String kDefaultServerUrl = 'wss://chess.qrbx.tech/ws';

class MultiplayerClient extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  bool _isConnected = false;
  bool _isConnecting = false;
  String? _currentRoomCode;
  PieceColor? _myColor;
  String? _errorMessage;

  // Event callbacks / controllers
  final _eventStreamController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get eventStream => _eventStreamController.stream;

  bool get isConnected => _isConnected;
  bool get isConnecting => _isConnecting;
  String? get currentRoomCode => _currentRoomCode;
  PieceColor? get myColor => _myColor;
  String? get errorMessage => _errorMessage;

  Future<bool> connect([String? serverUrl]) async {
    if (_isConnected) return true;
    _isConnecting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final uri = Uri.parse(serverUrl ?? kDefaultServerUrl);
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;

      _isConnected = true;
      _isConnecting = false;
      notifyListeners();

      _subscription = _channel!.stream.listen(
        _onMessageReceived,
        onError: (err) {
          _errorMessage = 'Connection error: $err';
          _isConnected = false;
          _isConnecting = false;
          notifyListeners();
        },
        onDone: () {
          _isConnected = false;
          _isConnecting = false;
          notifyListeners();
        },
      );
      return true;
    } catch (e) {
      _errorMessage = 'Could not connect to server: $e';
      _isConnected = false;
      _isConnecting = false;
      notifyListeners();
      return false;
    }
  }

  void _onMessageReceived(dynamic rawData) {
    try {
      final data = jsonDecode(rawData as String) as Map<String, dynamic>;
      final type = data['type'] as String?;

      if (type == 'room_created') {
        _currentRoomCode = data['roomCode'];
        final colorStr = data['assignedColor'] as String?;
        if (colorStr != null) {
          _myColor = colorStr == 'white' ? PieceColor.white : PieceColor.black;
        }
        notifyListeners();
      } else if (type == 'game_start') {
        _currentRoomCode = data['roomCode'];
        final yourColorStr = data['yourColor'] as String?;
        if (yourColorStr != null) {
          _myColor = yourColorStr == 'white' ? PieceColor.white : PieceColor.black;
        }
        notifyListeners();
      } else if (type == 'error') {
        _errorMessage = data['message'] as String?;
        notifyListeners();
      }

      _eventStreamController.add(data);
    } catch (e) {
      debugPrint('[MultiplayerClient] Parse error: $e');
    }
  }

  void createRoom({
    required int timeControl,
    required String colorPreference,
    required String playerName,
  }) {
    _myColor = null;
    _send({
      'type': 'create_room',
      'timeControl': timeControl,
      'colorPreference': colorPreference,
      'playerName': playerName,
    });
  }

  void joinRoom({
    required String roomCode,
    required String playerName,
  }) {
    _myColor = null;
    _send({
      'type': 'join_room',
      'roomCode': roomCode,
      'playerName': playerName,
    });
  }

  void quickMatch({
    required int timeControl,
    required String playerName,
  }) {
    _myColor = null;
    _send({
      'type': 'quick_match',
      'timeControl': timeControl,
      'playerName': playerName,
    });
  }

  void sendMove({
    required String from,
    required String to,
    String? promotion,
    String? san,
    String? uci,
  }) {
    _send({
      'type': 'make_move',
      'roomCode': _currentRoomCode,
      'from': from,
      'to': to,
      'promotion': promotion,
      'san': san,
      'uci': uci,
    });
  }

  void offerDraw() {
    _send({
      'type': 'offer_draw',
      'roomCode': _currentRoomCode,
    });
  }

  void acceptDraw() {
    _send({
      'type': 'accept_draw',
      'roomCode': _currentRoomCode,
    });
  }

  void declineDraw() {
    _send({
      'type': 'decline_draw',
      'roomCode': _currentRoomCode,
    });
  }

  void resign() {
    _send({
      'type': 'resign',
      'roomCode': _currentRoomCode,
    });
  }

  void notifyGameOverClient({required String reason, required String? winner}) {
    _send({
      'type': 'game_over_client',
      'roomCode': _currentRoomCode,
      'reason': reason,
      'winner': winner,
    });
  }

  void requestRematch() {
    _send({
      'type': 'rematch_request',
      'roomCode': _currentRoomCode,
    });
  }

  void acceptRematch() {
    _send({
      'type': 'rematch_accept',
      'roomCode': _currentRoomCode,
    });
  }

  void _send(Map<String, dynamic> data) {
    if (_channel != null && _isConnected) {
      final token = AuthService().authToken;
      _channel!.sink.add(jsonEncode({
        ...data,
        if (token != null && token.isNotEmpty) 'token': token,
      }));
    }
  }

  void setMyColor(PieceColor color) {
    _myColor = color;
    notifyListeners();
  }

  void disconnect() {
    _subscription?.cancel();
    _channel?.sink.close();
    _isConnected = false;
    _isConnecting = false;
    _currentRoomCode = null;
    _myColor = null;
    notifyListeners();
  }

  @override
  void dispose() {
    disconnect();
    _eventStreamController.close();
    super.dispose();
  }
}
