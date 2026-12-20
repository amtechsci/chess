import 'package:flutter/material.dart';
import '../engine/board_position.dart';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../models/board_theme.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../widgets/chessboard_widget.dart';

class DailyPuzzleScreen extends StatefulWidget {
  const DailyPuzzleScreen({super.key});

  @override
  State<DailyPuzzleScreen> createState() => _DailyPuzzleScreenState();
}

class _DailyPuzzleScreenState extends State<DailyPuzzleScreen> {
  late ChessEngine _engine;
  final AudioService _audio = AudioService();

  Square? _selectedSquare;
  List<Move> _legalMoves = [];
  Move? _lastMove;
  bool _isSolved = false;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    _initPuzzle();
  }

  void _initPuzzle() {
    // Puzzle: Back-Rank Checkmate in 1!
    // Black King at g8 trapped behind f7, g7, h7 pawns.
    // White Rook on d1 moves to d8# for decisive checkmate!
    _engine = ChessEngine();
    _engine.loadFen('6k1/5ppp/r7/8/8/2N5/5PPP/3R2K1 w - - 0 1');
    _selectedSquare = null;
    _legalMoves = [];
    _lastMove = null;
    _isSolved = false;
    _hasFailed = false;
  }

  void _onSquareTapped(Square square) {
    if (_isSolved) return;

    final piece = _engine.pieceAt(square);

    // If square has white piece, select it
    if (piece != null && piece.color == PieceColor.white) {
      setState(() {
        _selectedSquare = square;
        _legalMoves = _engine.generateLegalMoves().where((m) => m.from == square).toList();
        _hasFailed = false;
      });
      return;
    }

    // If square is selected, try to move
    if (_selectedSquare != null) {
      final moves = _legalMoves.where((m) => m.to == square).toList();
      if (moves.isNotEmpty) {
        final move = moves.first;
        final targetSquare = Square.fromAlgebraic('d8');
        final originSquare = Square.fromAlgebraic('d1');
        final isCorrectMove = (_selectedSquare == originSquare && square == targetSquare);

        final success = _engine.makeMove(move);
        if (success) {
          _lastMove = move;
          _selectedSquare = null;
          _legalMoves = [];

          if (isCorrectMove && _engine.status == GameStatus.checkmate) {
            _audio.playCheckmate();
            setState(() {
              _isSolved = true;
              _hasFailed = false;
            });
            AuthService().awardPuzzle(coinsReward: 150, xpReward: 50);
          } else {
            _audio.playMove();
            setState(() {
              _hasFailed = true;
            });
          }
        }
      } else {
        setState(() {
          _selectedSquare = null;
          _legalMoves = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = BoardThemeData.findById(AuthService().currentUser.equippedThemeId);

    return Scaffold(
      backgroundColor: const Color(0xFF14181F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E232B),
        elevation: 0,
        title: const Text('Daily Chess Puzzle', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset Puzzle',
            onPressed: () => setState(_initPuzzle),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Objective Card
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E232B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2ED573).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2ED573).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.extension, color: Color(0xFF2ED573), size: 24),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'White to Move: Mate in 1!',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Find the decisive back-rank checkmate',
                            style: TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7B731).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('🪙', style: TextStyle(fontSize: 12)),
                          SizedBox(width: 4),
                          Text(
                            '+150',
                            style: TextStyle(color: Color(0xFFF7B731), fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Chessboard
              Center(
                child: ChessboardWidget(
                  engine: _engine,
                  theme: theme,
                  isFlipped: false,
                  selectedSquare: _selectedSquare,
                  legalMovesForSelected: _legalMoves,
                  lastMove: _lastMove,
                  onSquareTapped: _onSquareTapped,
                ),
              ),

              const SizedBox(height: 16),

              // Status message / Feedback card
              if (_isSolved) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2ED573).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF2ED573), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle, color: Color(0xFF2ED573), size: 28),
                          SizedBox(width: 8),
                          Text(
                            'Puzzle Solved! 🎉',
                            style: TextStyle(
                              color: Color(0xFF2ED573),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Rook d1 to d8 is checkmate! You earned +150 Coins & +50 XP.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2ED573),
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Back to Home', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ] else if (_hasFailed) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 24),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Not the winning move! Try again.',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_initPuzzle),
                        child: const Text('Retry', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
