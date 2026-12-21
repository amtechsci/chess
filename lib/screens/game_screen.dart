import 'dart:async';
import 'package:flutter/material.dart';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../engine/board_position.dart';
import '../bot/chess_bot.dart';
import '../models/board_theme.dart';
import '../models/user_profile.dart';
import '../multiplayer/multiplayer_client.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../widgets/chessboard_widget.dart';
import '../widgets/chess_clock_widget.dart';
import '../widgets/promotion_dialog.dart';
import '../widgets/game_over_dialog.dart';

enum GameMode {
  vsBot,
  online,
  passAndPlay,
}

class GameScreen extends StatefulWidget {
  final GameMode mode;
  final BotDifficulty botDifficulty;
  final PieceColor playerColor; // For vsBot or Online
  final int initialTimeSeconds;
  final MultiplayerClient? multiplayerClient;
  final String? whitePlayerName;
  final String? blackPlayerName;
  final bool isSimulatedOnline;
  final int? opponentRating;

  const GameScreen({
    super.key,
    required this.mode,
    this.botDifficulty = BotDifficulty.medium,
    this.playerColor = PieceColor.white,
    this.initialTimeSeconds = 600, // 10 minutes default
    this.multiplayerClient,
    this.whitePlayerName,
    this.blackPlayerName,
    this.isSimulatedOnline = false,
    this.opponentRating,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late ChessEngine _engine;
  late ChessBot _bot;
  final AudioService _audio = AudioService();

  BoardThemeData _theme = BoardThemeData.emeraldGreen;
  late PieceColor _myColor;
  bool _isFlipped = false;
  Square? _selectedSquare;
  List<Move> _legalMovesForSelected = [];
  Move? _lastMove;

  // Clocks
  late int _whiteTime;
  late int _blackTime;
  Timer? _clockTimer;

  // Captured pieces tracking
  final List<ChessPiece> _capturedByWhite = [];
  final List<ChessPiece> _capturedByBlack = [];

  // Multiplayer subscription
  StreamSubscription? _multiplayerSub;
  bool _isBotThinking = false;
  bool _resultApplied = false;
  bool _gameOverShown = false;
  Timer? _onlineResultTimer;
  String _localGameId = DateTime.now().microsecondsSinceEpoch.toString();
  // Bot games pay practice coins once per game, even after an undo.
  String? _practicePaidGameId;
  PracticeReward? _practiceReward;

  // Undo & Mistake Coach feedback
  Square? _mistakeSquare;

  bool get _isSimulatedOnline =>
      widget.mode == GameMode.online &&
      (widget.multiplayerClient == null || widget.isSimulatedOnline);

  @override
  void initState() {
    super.initState();
    _engine = ChessEngine();
    _theme = BoardThemeData.findById(AuthService().currentUser.equippedThemeId);
    _bot = ChessBot(difficulty: widget.botDifficulty);
    _myColor = widget.playerColor;
    _isFlipped = _myColor == PieceColor.black;

    final isUntimed = widget.mode == GameMode.vsBot || widget.initialTimeSeconds <= 0;
    _whiteTime = isUntimed ? 0 : widget.initialTimeSeconds;
    _blackTime = isUntimed ? 0 : widget.initialTimeSeconds;

    if (!isUntimed) {
      _startClock();
    }

    if (widget.mode == GameMode.online && widget.multiplayerClient != null && !widget.isSimulatedOnline) {
      _setupMultiplayer();
    } else if (_isSimulatedOnline && _myColor == PieceColor.black) {
      _triggerSimulatedOnlineMove();
    } else if (widget.mode == GameMode.vsBot && _myColor == PieceColor.black) {
      // Bot is White and moves first!
      _triggerBotMove();
    }
  }

  void _setupMultiplayer() {
    final client = widget.multiplayerClient!;
    _multiplayerSub = client.eventStream.listen((event) {
      if (!mounted) return;
      final type = event['type'] as String?;

      if (type == 'move_made') {
        final from = Square.fromAlgebraic(event['from']);
        final to = Square.fromAlgebraic(event['to']);
        final promoStr = event['promotion'] as String?;
        final promo = _promotionFromServer(promoStr);

        final byColor = event['byColor'] as String?;
        // If move was made by opponent, apply it to local engine
        final isOpponentMove = (byColor != null && byColor != _myColor.name) ||
            (byColor == null && _engine.activeColor != _myColor);

        if (isOpponentMove) {
          final applied = _executeMove(Move(from: from, to: to, promotion: promo), isRemote: true);
          final fen = event['fen'] as String?;
          if (!applied && fen != null) _syncFromFen(fen);
        }

        setState(() {
          if (event['whiteTime'] != null) _whiteTime = event['whiteTime'];
          if (event['blackTime'] != null) _blackTime = event['blackTime'];
        });
      } else if (type == 'game_start') {
        // Rematch started! Server sends updated yourColor
        final yourColorStr = event['yourColor'] as String?;
        if (yourColorStr != null) {
          final newColor = yourColorStr == 'white' ? PieceColor.white : PieceColor.black;
          _resetGame(newPlayerColor: newColor);
        } else {
          _resetGame(swapColors: true);
        }
      } else if (type == 'draw_offered') {
        _showDrawOfferDialog();
      } else if (type == 'draw_declined') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Opponent declined your draw offer.')),
        );
      } else if (type == 'move_rejected') {
        final fen = event['fen'] as String?;
        if (fen != null) _syncFromFen(fen);
        final message = event['message'] as String? ?? 'Illegal move';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      } else if (type == 'game_over') {
        _handleServerGameOver(event);
      } else if (type == 'opponent_disconnected') {
        _handleServerGameOver({
          'reason': 'disconnect',
          'winner': _myColor.name,
        });
      } else if (type == 'rematch_requested') {
        _showRematchOfferDialog();
      }
    });
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_engine.isGameOver || !mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        if (_engine.activeColor == PieceColor.white) {
          _whiteTime = (_whiteTime - 1).clamp(0, 999999);
          if (_whiteTime == 0 && widget.mode != GameMode.online) {
            _handleTimeout(PieceColor.white);
          }
        } else {
          _blackTime = (_blackTime - 1).clamp(0, 999999);
          if (_blackTime == 0 && widget.mode != GameMode.online) {
            _handleTimeout(PieceColor.black);
          }
        }
      });
    });
  }

  void _handleTimeout(PieceColor timedOutColor) {
    _clockTimer?.cancel();
    _audio.playGameOver();
    final winner = timedOutColor.opposite;
    _recordGameResult(GameStatus.resigned, winner);
    _showGameOverDialog(
      status: GameStatus.resigned,
      winner: winner,
    );
  }

  PieceType? _promotionFromServer(String? promoStr) {
    if (promoStr == null || promoStr.isEmpty) return null;
    switch (promoStr.toLowerCase()[0]) {
      case 'q':
        return PieceType.queen;
      case 'r':
        return PieceType.rook;
      case 'b':
        return PieceType.bishop;
      case 'n':
        return PieceType.knight;
      default:
        return PieceType.queen;
    }
  }

  void _syncFromFen(String fen) {
    _engine.loadFen(fen);
    setState(() {
      _selectedSquare = null;
      _legalMovesForSelected = [];
      _lastMove = null;
    });
  }

  void _handleServerGameOver(Map<String, dynamic> event) {
    _onlineResultTimer?.cancel();
    _clockTimer?.cancel();
    _audio.playGameOver();
    final reason = event['reason'] as String?;
    final winnerStr = event['winner'] as String?;
    PieceColor? winner;
    if (winnerStr == 'white') winner = PieceColor.white;
    if (winnerStr == 'black') winner = PieceColor.black;

    final status = _statusForServerReason(reason);
    final detail = _detailForServerReason(reason, winner);
    if (event['persisted'] == true) {
      _resultApplied = true;
      AuthService().applyAuthoritativeResult(event);
    } else {
      _recordGameResult(status, winner);
    }
    _showGameOverDialog(status: status, winner: winner, detail: detail);
  }

  GameStatus _statusForServerReason(String? reason) {
    switch (reason) {
      case 'draw_agreed':
      case 'draw':
        return GameStatus.drawAgreed;
      case 'stalemate':
        return GameStatus.stalemate;
      case 'threefold':
        return GameStatus.drawThreefoldRepetition;
      case 'insufficient_material':
        return GameStatus.drawInsufficientMaterial;
      case 'fifty_move':
        return GameStatus.draw50MoveRule;
      case 'resignation':
      case 'disconnect':
      case 'timeout':
        return GameStatus.resigned;
      default:
        return GameStatus.checkmate;
    }
  }

  String? _detailForServerReason(String? reason, PieceColor? winner) {
    if (reason == 'disconnect') return 'Opponent disconnected.';
    if (reason == 'timeout') {
      return winner == _myColor ? 'Opponent ran out of time.' : 'You ran out of time.';
    }
    return null;
  }

  void _scheduleOnlineResult(GameStatus status, PieceColor? winner) {
    _onlineResultTimer?.cancel();
    _onlineResultTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || _resultApplied) return;
      _resultApplied = true;
      AuthService().recordMatch(
        isWin: winner == _myColor,
        isDraw: winner == null,
        clientGameId: _localGameId,
        syncToServer: false,
      );
    });
  }

  void _recordGameResult(GameStatus status, PieceColor? winner) {
    if (_resultApplied) return;
    _resultApplied = true;
    final isWin = winner == _myColor;
    final isDraw = winner == null;
    switch (widget.mode) {
      case GameMode.vsBot:
        // Unrated: the server can't see these moves, so they never change
        // rating or wins. They pay practice coins once per game.
        if (_practicePaidGameId == _localGameId) {
          _practiceReward = PracticeReward.none;
          return;
        }
        _practicePaidGameId = _localGameId;
        final user = AuthService().currentUser;
        final left = user.practiceRewardsLeftToday;
        _practiceReward = left > 0
            ? UserProfile.practiceRewardFor(isWin: isWin, isDraw: isDraw)
            : PracticeReward.none;
        AuthService().recordPracticeGame(
          isWin: isWin,
          isDraw: isDraw,
          clientGameId: _localGameId,
        );
        break;
      case GameMode.passAndPlay:
        // Both sides are played on one phone, so nobody earns anything.
        _practiceReward = PracticeReward.none;
        break;
      case GameMode.online:
        // Rated online games are settled by the server. This only runs when
        // the server didn't record the game, so it stays on this phone.
        AuthService().recordMatch(
          isWin: isWin,
          isDraw: isDraw,
          clientGameId: _localGameId,
          syncToServer: false,
        );
        break;
    }
  }

  void _showDrawOfferDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E232B),
        title: const Text('Draw Offered', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Your opponent offered a draw. Do you accept?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.multiplayerClient?.declineDraw();
            },
            child: const Text('Decline', style: TextStyle(color: Colors.redAccent)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.multiplayerClient?.acceptDraw();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
            child: const Text('Accept', style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  void _showRematchOfferDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E232B),
        title: const Text('Rematch Offered', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Opponent wants a rematch. Swap colors and play again?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Decline', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.multiplayerClient?.acceptRematch();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2ED573)),
            child: const Text('Accept', style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  void _onSquareTapped(Square square) async {
    if (_engine.isGameOver || _isBotThinking) return;

    // In online mode, prevent moving on opponent's turn
    if (widget.mode == GameMode.online && _engine.activeColor != _myColor) {
      return;
    }

    // In vsBot mode, prevent moving on Bot's turn
    if (widget.mode == GameMode.vsBot && _engine.activeColor != _myColor) {
      return;
    }

    final pieceOnSquare = _engine.pieceAt(square);

    // 1. If square clicked is a legal destination for currently selected piece:
    if (_selectedSquare != null) {
      final matchingMove = _legalMovesForSelected.cast<Move?>().firstWhere(
            (m) => m!.to == square,
            orElse: () => null,
          );

      if (matchingMove != null) {
        await _handlePlayerMoveSubmission(_selectedSquare!, square, matchingMove);
        return;
      }
    }

    // 2. Otherwise select piece if friendly
    if (pieceOnSquare != null && pieceOnSquare.color == _engine.activeColor) {
      setState(() {
        _selectedSquare = square;
        _legalMovesForSelected = _engine.getLegalMovesForSquare(square);
      });
    } else {
      setState(() {
        _selectedSquare = null;
        _legalMovesForSelected = [];
      });
    }
  }

  void _onPieceDropped(Square from, Square to) async {
    if (_engine.isGameOver || _isBotThinking) return;
    if (widget.mode == GameMode.online && _engine.activeColor != _myColor) return;
    if (widget.mode == GameMode.vsBot && _engine.activeColor != _myColor) return;

    final moves = _engine.getLegalMovesForSquare(from);
    final matchingMove = moves.cast<Move?>().firstWhere(
          (m) => m!.to == to,
          orElse: () => null,
        );

    if (matchingMove != null) {
      await _handlePlayerMoveSubmission(from, to, matchingMove);
    }
  }

  Future<void> _handlePlayerMoveSubmission(Square from, Square to, Move moveTemplate) async {
    final movingPiece = _engine.pieceAt(from);
    if (movingPiece == null) return;
    if (widget.mode == GameMode.online && movingPiece.color != _myColor) return;

    // Check for Pawn Promotion
    PieceType? promotionPiece;
    final isPawn = movingPiece.type == PieceType.pawn;
    final isPromoRank = (movingPiece.isWhite && to.rank == 7) ||
        (movingPiece.isBlack && to.rank == 0);

    if (isPawn && isPromoRank) {
      promotionPiece = await PromotionDialog.show(context, movingPiece.color);
      if (promotionPiece == null) return; // Cancelled
    }

    final finalMove = Move(
      from: from,
      to: to,
      promotion: promotionPiece,
      isEnPassant: moveTemplate.isEnPassant,
      isCastle: moveTemplate.isCastle,
    );

    _executeMove(finalMove);

    // If online with live multiplayer client, broadcast to server
    if (widget.mode == GameMode.online && widget.multiplayerClient != null && !widget.isSimulatedOnline) {
      widget.multiplayerClient!.sendMove(
        from: finalMove.from.algebraic,
        to: finalMove.to.algebraic,
        promotion: promotionPiece?.name[0],
        san: _lastMove?.san,
        uci: finalMove.uci,
      );
    } else if (_isSimulatedOnline && !_engine.isGameOver) {
      _triggerSimulatedOnlineMove();
    }

    // If vsBot, trigger Bot's move
    if (widget.mode == GameMode.vsBot && !_engine.isGameOver) {
      _triggerBotMove();
    }
  }

  bool _executeMove(Move move, {bool isRemote = false}) {
    final piece = _engine.pieceAt(move.from);
    final targetPiece = _engine.pieceAt(move.to);

    final success = _engine.makeMove(move);
    if (!success) return false;

    // Audio & haptic feedback
    if (_engine.status == GameStatus.checkmate) {
      _audio.playGameOver();
    } else if (_engine.status == GameStatus.check) {
      _audio.playCheck();
    } else if (move.isCastle) {
      _audio.playCastle();
    } else if (move.isCapture || targetPiece != null) {
      _audio.playCapture();
    } else {
      _audio.playMove();
    }

    // Track captured pieces
    if (targetPiece != null) {
      if (targetPiece.isWhite) {
        _capturedByBlack.add(targetPiece);
      } else {
        _capturedByWhite.add(targetPiece);
      }
    } else if (move.isEnPassant) {
      final capturedPawn = ChessPiece(
        type: PieceType.pawn,
        color: piece!.color.opposite,
      );
      if (capturedPawn.isWhite) {
        _capturedByBlack.add(capturedPawn);
      } else {
        _capturedByWhite.add(capturedPawn);
      }
    }

    setState(() {
      _lastMove = _engine.moveHistory.isNotEmpty ? _engine.moveHistory.last : null;
      _selectedSquare = null;
      _legalMovesForSelected = [];
      _mistakeSquare = null;
    });

    if (_engine.isGameOver) {
      _clockTimer?.cancel();
      if (widget.mode == GameMode.online) {
        _showGameOverDialog(status: _engine.status, winner: _engine.winner);
        _scheduleOnlineResult(_engine.status, _engine.winner);
      } else {
        _recordGameResult(_engine.status, _engine.winner);
        _showGameOverDialog(status: _engine.status, winner: _engine.winner);
      }
    }
    return true;
  }

  Future<void> _triggerBotMove() async {
    if (!mounted || _engine.isGameOver) return;
    setState(() => _isBotThinking = true);
    // Add natural human-friendly pause (900ms - 1600ms) so bot does not move in a split second
    final delayMs = 900 + (DateTime.now().microsecondsSinceEpoch % 700);
    await Future.delayed(Duration(milliseconds: delayMs));
    if (!mounted || _engine.isGameOver) {
      if (mounted) setState(() => _isBotThinking = false);
      return;
    }

    final bestMove = await _bot.getBestMove(_engine);
    if (!mounted) return;
    setState(() => _isBotThinking = false);

    if (bestMove != null && !_engine.isGameOver) {
      _executeMove(bestMove);
    }
  }

  int _calculateHumanDeliberationMs() {
    final rand = DateTime.now().microsecondsSinceEpoch;
    final moveCount = _engine.moveHistory.length;
    final oppColor = _myColor.opposite;
    final oppTime = oppColor == PieceColor.white ? _whiteTime : _blackTime;

    // Time scramble: if less than 15s remaining, blitz fast like a real human (1.2s - 2.5s)
    if (oppTime > 0 && oppTime < 15) {
      return 1200 + (rand % 1300);
    }

    final lastMove = _engine.moveHistory.isNotEmpty ? _engine.moveHistory.last : null;
    final isUnderCheck = _engine.status == GameStatus.check;
    final wasCaptured = lastMove?.isCapture ?? false;

    // Critical response: in check or after taking a piece, real humans calculate (4.5s - 8.5s)
    if (isUnderCheck || wasCaptured) {
      return 4500 + (rand % 4000);
    }

    // Book openings: first 3 full moves (2.2s - 4.5s)
    if (moveCount < 6) {
      return 2200 + (rand % 2300);
    }

    // Standard middlegame / endgame: real person thinking (3.5s - 7.5s)
    return 3500 + (rand % 4000);
  }

  Future<void> _triggerSimulatedOnlineMove() async {
    if (!mounted || _engine.isGameOver) return;
    setState(() => _isBotThinking = true);

    // Play like real human: take authentic time depending on board state & time remaining
    final delayMs = _calculateHumanDeliberationMs();
    await Future.delayed(Duration(milliseconds: delayMs));
    if (!mounted || _engine.isGameOver) {
      if (mounted) setState(() => _isBotThinking = false);
      return;
    }

    final bestMove = await _bot.getBestMove(_engine);
    if (!mounted) return;
    setState(() => _isBotThinking = false);

    if (bestMove != null && !_engine.isGameOver) {
      _executeMove(bestMove);
    }
  }

  void _showGameOverDialog({required GameStatus status, PieceColor? winner, String? detail}) {
    if (_gameOverShown || !mounted) return;
    _gameOverShown = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => GameOverDialog(
        status: status,
        winner: winner,
        playerColor: _myColor,
        detail: detail,
        serverRated: widget.mode == GameMode.online,
        practiceReward: widget.mode == GameMode.online ? null : (_practiceReward ?? PracticeReward.none),
        onRematch: () {
          if (widget.mode == GameMode.online && widget.multiplayerClient != null && !widget.isSimulatedOnline) {
            widget.multiplayerClient?.requestRematch();
          } else if (_isSimulatedOnline) {
            _resetGame(swapColors: true);
          } else {
            _resetGame();
          }
        },
        onHome: () => Navigator.of(context).pop(),
        onUndo: (widget.mode == GameMode.vsBot && _engine.moveHistory.isNotEmpty)
            ? () {
                _handleUndoMove();
              }
            : null,
      ),
    );
  }

  void _resetGame({bool swapColors = false, PieceColor? newPlayerColor}) {
    final isUntimed = widget.mode == GameMode.vsBot || widget.initialTimeSeconds <= 0;
    setState(() {
      _engine.reset();
      _capturedByWhite.clear();
      _capturedByBlack.clear();
      _selectedSquare = null;
      _legalMovesForSelected = [];
      _lastMove = null;
      _mistakeSquare = null;
      _whiteTime = isUntimed ? 0 : widget.initialTimeSeconds;
      _blackTime = isUntimed ? 0 : widget.initialTimeSeconds;
      _resultApplied = false;
      _gameOverShown = false;
      _localGameId = DateTime.now().microsecondsSinceEpoch.toString();
      _practiceReward = null;
      if (newPlayerColor != null) {
        _myColor = newPlayerColor;
        _isFlipped = (_myColor == PieceColor.black);
      } else if (swapColors) {
        _myColor = _myColor.opposite;
        _isFlipped = (_myColor == PieceColor.black);
      }
    });
    if (!isUntimed) {
      _startClock();
    }
    if (_isSimulatedOnline && _isFlipped) {
      _triggerSimulatedOnlineMove();
    } else if (widget.mode == GameMode.vsBot && _isFlipped) {
      _triggerBotMove();
    }
  }

  int _calculateMaterialAdvantage(PieceColor color) {
    int whiteTotal = _capturedByBlack.fold(0, (sum, p) => sum + p.baseValue);
    int blackTotal = _capturedByWhite.fold(0, (sum, p) => sum + p.baseValue);
    final diff = (blackTotal - whiteTotal) ~/ 100;
    return color == PieceColor.white ? diff : -diff;
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _onlineResultTimer?.cancel();
    _multiplayerSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topColor = _isFlipped ? PieceColor.white : PieceColor.black;
    final bottomColor = _isFlipped ? PieceColor.black : PieceColor.white;

    final whiteDisplay = widget.whitePlayerName ?? 'White Player';
    final blackDisplay = widget.blackPlayerName ?? 'Black Player';

    String topName;
    String bottomName;

    if (widget.mode == GameMode.online) {
      final myDisplayName = _myColor == PieceColor.white ? whiteDisplay : blackDisplay;
      final oppDisplayName = _myColor == PieceColor.white ? blackDisplay : whiteDisplay;
      final isBottomMyColor = (bottomColor == _myColor);
      bottomName = isBottomMyColor ? '$myDisplayName (You)' : '$oppDisplayName (Opponent)';
      topName = isBottomMyColor ? '$oppDisplayName (Opponent)' : '$myDisplayName (You)';
    } else if (widget.mode == GameMode.vsBot) {
      if (_isFlipped) {
        topName = widget.whitePlayerName ?? 'You';
        bottomName = 'Bot (${widget.botDifficulty.displayName})';
      } else {
        topName = 'Bot (${widget.botDifficulty.displayName})';
        bottomName = widget.whitePlayerName ?? 'You';
      }
    } else {
      topName = topColor == PieceColor.white ? whiteDisplay : blackDisplay;
      bottomName = bottomColor == PieceColor.white ? whiteDisplay : blackDisplay;
    }

    final isMyTurn = (_engine.activeColor == _myColor);
    // Short screens get slimmer player cards so the board can be bigger.
    final compact = MediaQuery.sizeOf(context).height < 720;

    return PopScope(
      canPop: _engine.isGameOver,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final leave = await _confirmLeaveGame();
        if (leave && mounted) {
          nav.pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF14181F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1E232B),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Leave Game',
            onPressed: () async {
              final nav = Navigator.of(context);
              final leave = await _confirmLeaveGame();
              if (leave && mounted) {
                nav.pop();
              }
            },
          ),
          title: Row(
            children: [
              Text(
                widget.mode == GameMode.vsBot
                    ? 'vs Bot'
                    : (widget.mode == GameMode.online ? 'Online Game' : 'Pass & Play'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (_isBotThinking) ...[
                const SizedBox(width: 10),
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF45AAF2)),
                ),
              ],
            ],
          ),
          actions: [
            // Theme switcher
            PopupMenuButton<BoardThemeData>(
              icon: const Icon(Icons.palette_outlined),
              tooltip: 'Board Theme',
              onSelected: (theme) => setState(() => _theme = theme),
              itemBuilder: (ctx) => BoardThemeData.allThemes
                  // Only boards the player owns; the rest are sold in the shop.
                  .where((t) => t.price == 0 || AuthService().currentUser.unlockedThemes.contains(t.id))
                  .map((t) {
                return PopupMenuItem(
                  value: t,
                  child: Row(
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: t.darkSquareColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(t.name),
                    ],
                  ),
                );
              }).toList(),
            ),
            // Board flip
            IconButton(
              icon: const Icon(Icons.flip_camera_android),
              tooltip: 'Flip Board',
              onPressed: () => setState(() => _isFlipped = !_isFlipped),
            ),
          ],
        ),
      body: SafeArea(
        child: Column(
          children: [
            // Players and board stay together as one group, centred in the
            // space above the move list, so tall phones show no empty bands
            // between the clocks and the board.
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
            // Top Player Clock
            ChessClockWidget(
              playerName: topName,
              playerColor: topColor,
              secondsRemaining: topColor == PieceColor.white ? _whiteTime : _blackTime,
              isActive: _engine.activeColor == topColor && !_engine.isGameOver,
              capturedPieces: topColor == PieceColor.white ? _capturedByWhite : _capturedByBlack,
              materialAdvantage: _calculateMaterialAdvantage(topColor),
              isTop: true,
              compact: compact,
              showTimer: widget.mode != GameMode.vsBot && widget.initialTimeSeconds > 0,
            ),

            // Turn Indicator Pill
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: _engine.isGameOver
                      ? Colors.white10
                      : (isMyTurn ? const Color(0xFF2ED573).withValues(alpha: 0.15) : const Color(0xFFFFA502).withValues(alpha: 0.12)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _engine.isGameOver
                        ? Colors.white24
                        : (isMyTurn ? const Color(0xFF2ED573) : const Color(0xFFFFA502)),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _engine.isGameOver
                            ? Colors.grey
                            : (isMyTurn ? const Color(0xFF2ED573) : const Color(0xFFFFA502)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _engine.isGameOver
                          ? 'GAME OVER'
                          : (widget.mode == GameMode.online
                              ? (isMyTurn
                                  ? 'YOUR TURN (${_myColor.name.toUpperCase()})'
                                  : 'OPPONENT\'S TURN (${_myColor.opposite.name.toUpperCase()})')
                              : (_engine.activeColor == PieceColor.white ? 'WHITE\'S TURN' : 'BLACK\'S TURN')),
                      style: TextStyle(
                        color: _engine.isGameOver
                            ? Colors.white70
                            : (isMyTurn ? const Color(0xFF2ED573) : const Color(0xFFFFA502)),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (_engine.status == GameStatus.check && !_engine.isGameOver) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF4757),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'CHECK',
                          style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Chessboard: as large as the space allows, always square.
            Flexible(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: 4),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ChessboardWidget(
                  engine: _engine,
                  theme: _theme,
                  isFlipped: _isFlipped,
                  selectedSquare: _selectedSquare,
                  legalMovesForSelected: _legalMovesForSelected,
                  lastMove: _lastMove,
                  mistakeSquare: _mistakeSquare,
                  onSquareTapped: _onSquareTapped,
                  onPieceDropped: _onPieceDropped,
                ),
                ),
              ),
            ),

            // Bottom Player Clock
            ChessClockWidget(
              playerName: bottomName,
              playerColor: bottomColor,
              secondsRemaining: bottomColor == PieceColor.white ? _whiteTime : _blackTime,
              isActive: _engine.activeColor == bottomColor && !_engine.isGameOver,
              capturedPieces: bottomColor == PieceColor.white ? _capturedByWhite : _capturedByBlack,
              materialAdvantage: _calculateMaterialAdvantage(bottomColor),
              isTop: false,
              compact: compact,
              showTimer: widget.mode != GameMode.vsBot && widget.initialTimeSeconds > 0,
            ),
                ],
              ),
            ),

            // Move notation ribbon
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              color: const Color(0xFF1E232B),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                reverse: true,
                itemCount: _engine.moveHistory.length,
                itemBuilder: (context, idx) {
                  final moveIdx = _engine.moveHistory.length - 1 - idx;
                  final move = _engine.moveHistory[moveIdx];
                  final moveNumber = (moveIdx ~/ 2) + 1;
                  final isWhiteMove = moveIdx % 2 == 0;

                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        isWhiteMove ? '$moveNumber. ${move.san}' : '${move.san}',
                        style: TextStyle(
                          color: moveIdx == _engine.moveHistory.length - 1
                              ? const Color(0xFF2ED573)
                              : Colors.white70,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Bottom action buttons
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFF14181F),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.flag_outlined, color: Colors.redAccent),
                    tooltip: 'Resign',
                    onPressed: _showResignConfirmation,
                  ),
                  IconButton(
                    icon: const Icon(Icons.handshake_outlined, color: Colors.amberAccent),
                    tooltip: 'Offer Draw',
                    onPressed: _showDrawConfirmation,
                  ),
                  if (widget.mode == GameMode.vsBot || widget.mode == GameMode.passAndPlay) ...[
                    IconButton(
                      icon: const Icon(Icons.undo_rounded, color: Color(0xFF2ED573)),
                      tooltip: 'Undo Move',
                      onPressed: _canUndo() ? _handleUndoMove : null,
                    ),
                    IconButton(
                      icon: const Icon(Icons.redo_rounded, color: Color(0xFF2ED573)),
                      tooltip: 'Redo Move',
                      onPressed: _canRedo() ? _handleRedoMove : null,
                    ),
                    IconButton(
                      icon: const Icon(Icons.restart_alt, color: Colors.blueAccent),
                      tooltip: 'New Game',
                      onPressed: _showRestartConfirmation,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  bool _canUndo() {
    if (_isBotThinking) return false;
    if (_engine.isGameOver && widget.mode == GameMode.vsBot && _engine.moveHistory.isNotEmpty) {
      return true;
    }
    if (widget.mode == GameMode.vsBot) {
      return _engine.moveHistory.isNotEmpty;
    }
    if (widget.mode == GameMode.passAndPlay) {
      return _engine.canUndo;
    }
    return false;
  }

  bool _canRedo() {
    if (_isBotThinking) return false;
    if (_engine.isGameOver) return false;
    if (widget.mode == GameMode.vsBot) {
      return _engine.canRedo;
    }
    if (widget.mode == GameMode.passAndPlay) {
      return _engine.canRedo;
    }
    return false;
  }

  void _handleUndoMove() {
    if (!_canUndo()) return;

    if (widget.mode == GameMode.vsBot) {
      _undoBotModeTurn();
    } else if (widget.mode == GameMode.passAndPlay) {
      _undoSingleMove();
    }
  }

  void _handleRedoMove() {
    if (!_canRedo()) return;

    if (widget.mode == GameMode.vsBot) {
      _redoBotModeTurn();
    } else if (widget.mode == GameMode.passAndPlay) {
      _redoSingleMove();
    }
  }

  void _redoBotModeTurn() {
    if (!_engine.canRedo) return;

    // Redo player's undone move
    final playerMove = _engine.redo();
    if (playerMove != null) {
      _trackCaptureOnRedo(playerMove);
    }

    // Redo bot's undone move if one was also undone
    if (_engine.canRedo) {
      final botMove = _engine.redo();
      if (botMove != null) {
        _trackCaptureOnRedo(botMove);
      }
    }

    setState(() {
      _selectedSquare = null;
      _legalMovesForSelected = [];
      _lastMove = _engine.moveHistory.isNotEmpty ? _engine.moveHistory.last : null;
      _mistakeSquare = null;
    });

    _audio.playMove();
  }

  void _redoSingleMove() {
    final redone = _engine.redo();
    if (redone != null) {
      _trackCaptureOnRedo(redone);
      setState(() {
        _selectedSquare = null;
        _legalMovesForSelected = [];
        _lastMove = _engine.moveHistory.isNotEmpty ? _engine.moveHistory.last : null;
        _mistakeSquare = null;
      });
      _audio.playMove();
    }
  }

  void _trackCaptureOnRedo(Move move) {
    if (move.capturedPiece != null) {
      if (move.capturedPiece!.isWhite) {
        _capturedByBlack.add(move.capturedPiece!);
      } else {
        _capturedByWhite.add(move.capturedPiece!);
      }
    }
  }

  void _undoBotModeTurn() {
    if (_engine.moveHistory.isEmpty) return;

    final wasGameOver = _engine.isGameOver || _gameOverShown;
    _gameOverShown = false;
    _resultApplied = false;

    Move? botMove;
    Move? playerMove;

    // If it's player's turn, bot played last move and player played the one before
    if (_engine.activeColor == _myColor) {
      if (_engine.canUndo) {
        botMove = _engine.undo();
        if (botMove != null) _untrackCapture(botMove);
      }
      if (_engine.canUndo) {
        playerMove = _engine.undo();
        if (playerMove != null) _untrackCapture(playerMove);
      }
    } else {
      // It's bot's turn (e.g. player just moved)
      if (_engine.canUndo) {
        playerMove = _engine.undo();
        if (playerMove != null) _untrackCapture(playerMove);
      }
    }

    if (playerMove == null && botMove != null) {
      playerMove = botMove;
      botMove = null;
    }

    if (playerMove != null) {
      _analyzeMistake(playerMove, botMove);
    }

    setState(() {
      _selectedSquare = null;
      _legalMovesForSelected = [];
      _lastMove = _engine.moveHistory.isNotEmpty ? _engine.moveHistory.last : null;
    });

    if (wasGameOver && widget.initialTimeSeconds > 0) {
      _startClock();
    }

    _audio.playMove();
  }

  void _undoSingleMove() {
    final undone = _engine.undo();
    if (undone != null) {
      _untrackCapture(undone);
      setState(() {
        _selectedSquare = null;
        _legalMovesForSelected = [];
        _lastMove = _engine.moveHistory.isNotEmpty ? _engine.moveHistory.last : null;
        _mistakeSquare = null;
      });
      _audio.playMove();
    }
  }

  void _untrackCapture(Move move) {
    if (move.capturedPiece != null) {
      if (move.capturedPiece!.isWhite) {
        _capturedByBlack.remove(move.capturedPiece!);
      } else {
        _capturedByWhite.remove(move.capturedPiece!);
      }
    }
  }

  void _analyzeMistake(Move playerMove, Move? botMove) {
    _mistakeSquare = playerMove.to;
  }

  Future<bool> _confirmLeaveGame() async {
    if (_engine.isGameOver) return true;
    final isOnline = widget.mode == GameMode.online;

    final bool? shouldLeave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E232B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 26),
            const SizedBox(width: 10),
            const Text('Leave Match?', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          isOnline
              ? 'Leaving an active online match will count as an immediate forfeit and loss. Are you sure you want to exit?'
              : 'Are you sure you want to exit? Your active game progress will be lost.',
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Playing', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4757),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              isOnline ? 'Forfeit & Leave' : 'Leave Game',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (shouldLeave == true) {
      if (widget.mode == GameMode.online && widget.multiplayerClient != null && !widget.isSimulatedOnline) {
        widget.multiplayerClient?.resign();
      } else if (_isSimulatedOnline) {
        _recordGameResult(GameStatus.resigned, _myColor.opposite);
      }
      return true;
    }
    return false;
  }

  Future<void> _showResignConfirmation() async {
    if (_engine.isGameOver) return;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E232B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.flag_outlined, color: Colors.redAccent, size: 26),
            const SizedBox(width: 10),
            const Text('Resign Match?', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          'Are you sure you want to resign this match? Your opponent will be awarded victory.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Playing', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4757),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Resign', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      if (widget.mode == GameMode.online && widget.multiplayerClient != null && !widget.isSimulatedOnline) {
        widget.multiplayerClient?.resign();
      } else {
        _engine.resign(_myColor);
        _recordGameResult(GameStatus.resigned, _myColor.opposite);
        _showGameOverDialog(
          status: GameStatus.resigned,
          winner: _myColor.opposite,
        );
      }
    }
  }

  Future<void> _showDrawConfirmation() async {
    if (_engine.isGameOver) return;
    final isOnline = widget.mode == GameMode.online;

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E232B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.handshake_outlined, color: Colors.amberAccent, size: 26),
            const SizedBox(width: 10),
            Text(isOnline ? 'Offer Draw?' : 'Agree to Draw?',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          isOnline
              ? 'Send a draw proposal to your opponent? If they accept, the game ends in a tie.'
              : 'Are you sure you want to end this game in an agreed draw?',
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF7B731),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              isOnline ? 'Send Offer' : 'Agree Draw',
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      if (widget.mode == GameMode.online && widget.multiplayerClient != null && !widget.isSimulatedOnline) {
        widget.multiplayerClient?.offerDraw();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draw offer sent!')),
        );
      } else if (_isSimulatedOnline) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draw offer sent to opponent...')),
        );
        Future.delayed(const Duration(milliseconds: 1400), () {
          if (!mounted || _engine.isGameOver) return;
          final oppAdvantage = _calculateMaterialAdvantage(_myColor.opposite);
          if (oppAdvantage <= 1) {
            _engine.agreeDraw();
            _recordGameResult(GameStatus.drawAgreed, null);
            _showGameOverDialog(status: GameStatus.drawAgreed, detail: 'Opponent accepted your draw offer.');
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Opponent declined your draw offer.')),
            );
          }
        });
      } else {
        _engine.agreeDraw();
        _recordGameResult(GameStatus.drawAgreed, null);
        _showGameOverDialog(status: GameStatus.drawAgreed);
      }
    }
  }

  Future<void> _showRestartConfirmation() async {
    if (_engine.isGameOver) {
      _resetGame();
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E232B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.restart_alt, color: Colors.blueAccent, size: 26),
            const SizedBox(width: 10),
            const Text('Restart Match?', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          'Are you sure you want to restart? The current match progress will be discarded.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF45AAF2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Restart', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      _resetGame();
    }
  }
}
