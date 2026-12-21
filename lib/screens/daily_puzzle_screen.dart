import 'dart:async';

import 'package:flutter/material.dart';

import '../engine/board_position.dart';
import '../engine/chess_engine.dart';
import '../engine/chess_piece.dart';
import '../models/board_theme.dart';
import '../puzzles/chess_puzzle.dart';
import '../puzzles/puzzle_session.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../services/daily_puzzle_service.dart';
import '../widgets/chessboard_widget.dart';
import '../widgets/promotion_dialog.dart';

enum _Feedback { opponentMoving, yourTurn, correct, wrong, solved }

class DailyPuzzleScreen extends StatefulWidget {
  /// Puzzle to show. Defaults to today's daily puzzle.
  final ChessPuzzle? puzzle;

  const DailyPuzzleScreen({super.key, this.puzzle});

  @override
  State<DailyPuzzleScreen> createState() => _DailyPuzzleScreenState();
}

class _DailyPuzzleScreenState extends State<DailyPuzzleScreen> {
  static const Color _green = Color(0xFF2ED573);
  static const Color _gold = Color(0xFFF7B731);
  static const Color _panel = Color(0xFF1E232B);

  final AudioService _audio = AudioService();
  final DailyPuzzleService _service = DailyPuzzleService();

  late final ChessPuzzle _puzzle;
  late PuzzleSession _session;

  Square? _selectedSquare;
  List<Move> _legalMoves = [];
  Square? _hintSquare;
  Square? _wrongSquare;
  _Feedback _feedback = _Feedback.opponentMoving;
  DailyPuzzleReward? _reward;
  bool _rewardAlreadyTaken = false;
  bool _revealedBeforeSolve = false;

  final List<Timer> _timers = [];
  Timer? _clockTimer;

  bool get _isToday => widget.puzzle == null;

  @override
  void initState() {
    super.initState();
    _puzzle = widget.puzzle ?? _service.todaysPuzzle;
    _session = PuzzleSession(_puzzle);
    _service.load().then((progress) {
      if (!mounted) return;
      setState(() {
        _rewardAlreadyTaken = progress.rewardClaimedOn(_service.today);
        _revealedBeforeSolve = progress.revealedOn(_service.today);
      });
    });
    _startPuzzle();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _feedback == _Feedback.solved) setState(() {});
    });
  }

  @override
  void dispose() {
    _cancelPending();
    _clockTimer?.cancel();
    super.dispose();
  }

  void _later(Duration delay, VoidCallback action) {
    _timers.add(Timer(delay, () {
      if (mounted) action();
    }));
  }

  void _cancelPending() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _startPuzzle() {
    _cancelPending();
    _session.restart();
    _selectedSquare = null;
    _legalMoves = [];
    _hintSquare = null;
    _wrongSquare = null;
    _feedback = _Feedback.opponentMoving;
    _later(const Duration(milliseconds: 700), () {
      setState(() {
        _session.playOpeningMove();
        _feedback = _Feedback.yourTurn;
      });
      _playSoundFor(_session.lastMove);
    });
  }

  void _restart() {
    setState(() {
      _session = PuzzleSession(_puzzle);
      _reward = null;
      _startPuzzle();
    });
  }

  void _playSoundFor(Move? move) {
    if (move == null) return;
    final status = _session.engine.status;
    if (status == GameStatus.checkmate) {
      _audio.playCheckmate();
    } else if (status == GameStatus.check) {
      _audio.playCheck();
    } else if (move.isCapture) {
      _audio.playCapture();
    } else if (move.isCastle) {
      _audio.playCastle();
    } else {
      _audio.playMove();
    }
  }

  void _onSquareTapped(Square square) {
    if (!_session.isPlayersTurn) return;
    final piece = _session.engine.pieceAt(square);

    if (piece != null && piece.color == _puzzle.solverColor) {
      setState(() {
        _selectedSquare = square;
        _legalMoves = _session.engine.getLegalMovesForSquare(square);
      });
      return;
    }

    final from = _selectedSquare;
    if (from != null && _legalMoves.any((m) => m.to == square)) {
      _attemptMove(from, square);
    } else {
      setState(() {
        _selectedSquare = null;
        _legalMoves = [];
      });
    }
  }

  void _onPieceDropped(Square from, Square to) {
    if (!_session.isPlayersTurn) return;
    final piece = _session.engine.pieceAt(from);
    if (piece == null || piece.color != _puzzle.solverColor) return;
    final legal = _session.engine.getLegalMovesForSquare(from);
    if (legal.any((m) => m.to == to)) _attemptMove(from, to);
  }

  Future<void> _attemptMove(Square from, Square to) async {
    PieceType? promotion;
    final candidates =
        _session.engine.getLegalMovesForSquare(from).where((m) => m.to == to).toList();
    final expected = _session.expectedMove;
    final isPromotion = candidates.any((m) => m.promotion != null);
    final expectedHere = expected != null && expected.startsWith('${from.algebraic}${to.algebraic}');
    if (isPromotion && !expectedHere) {
      promotion = await PromotionDialog.show(context, _puzzle.solverColor);
      if (promotion == null || !mounted) return;
    }

    final result = _session.tryMove(from, to, promotion: promotion);
    if (result == PuzzleMoveResult.illegal) return;
    _playSoundFor(_session.lastMove);

    setState(() {
      _selectedSquare = null;
      _legalMoves = [];
      _hintSquare = null;
    });

    switch (result) {
      case PuzzleMoveResult.wrong:
        setState(() {
          _feedback = _Feedback.wrong;
          _wrongSquare = to;
        });
        _later(const Duration(milliseconds: 750), () {
          setState(() {
            _session.takeBackWrongMove();
            _wrongSquare = null;
          });
        });
        break;
      case PuzzleMoveResult.correct:
        setState(() => _feedback = _Feedback.correct);
        _later(const Duration(milliseconds: 550), () {
          setState(() {
            _session.playReply();
            _feedback = _Feedback.yourTurn;
          });
          _playSoundFor(_session.lastMove);
        });
        break;
      case PuzzleMoveResult.solved:
        await _onSolved();
        break;
      case PuzzleMoveResult.illegal:
        break;
    }
  }

  @visibleForTesting
  PuzzleSession get debugSession => _session;

  /// Plays a move as if the player made it on the board. For tests.
  @visibleForTesting
  Future<void> debugPlay(Square from, Square to) => _attemptMove(from, to);

  Future<void> _onSolved() async {
    setState(() => _feedback = _Feedback.solved);
    if (!_isToday) return;
    final reward = await _service.recordSolved();
    if (!mounted) return;
    setState(() {
      _reward = reward;
      if (reward.isPaid) _rewardAlreadyTaken = true;
    });
  }

  void _showHint() {
    if (!_session.isPlayersTurn) return;
    setState(() => _hintSquare = _session.useHint());
  }

  Future<void> _showSolution() async {
    if (_session.isSolved) return;
    final willCostReward = _isToday && !_rewardAlreadyTaken && !_revealedBeforeSolve;
    if (willCostReward) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('Show the solution?', style: TextStyle(color: Colors.white)),
          content: const Text(
            "If you look at the solution, today's puzzle won't pay its 150 coins.",
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep trying')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Show it')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await _service.markSolutionRevealed();
      if (!mounted) return;
      setState(() => _revealedBeforeSolve = true);
    }
    _cancelPending();
    setState(() {
      _selectedSquare = null;
      _legalMoves = [];
      _hintSquare = null;
      _wrongSquare = null;
      if (_session.waitingForTakeBack) _session.takeBackWrongMove();
      if (!_session.opponentHasMoved) _session.playOpeningMove();
    });
    _stepSolution();
  }

  void _stepSolution() {
    if (!mounted) return;
    if (!_session.stepSolution()) {
      setState(() => _feedback = _Feedback.solved);
      return;
    }
    _playSoundFor(_session.lastMove);
    setState(() {
      if (_session.isSolved) _feedback = _Feedback.solved;
    });
    if (!_session.isSolved) {
      _later(const Duration(milliseconds: 800), _stepSolution);
    }
  }

  String _timeToNextPuzzle() {
    final now = _service.today;
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final left = midnight.difference(now);
    final h = left.inHours;
    final m = left.inMinutes % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = BoardThemeData.findById(AuthService().currentUser.equippedThemeId);
    final number = _isToday ? _service.todaysNumber : _puzzle.id;

    return Scaffold(
      backgroundColor: const Color(0xFF14181F),
      appBar: AppBar(
        backgroundColor: _panel,
        elevation: 0,
        title: Text('Daily Puzzle #$number',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Start again',
            onPressed: _restart,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildObjectiveCard(),
              const SizedBox(height: 12),
              _buildStatusBar(),
              const SizedBox(height: 10),
              Center(
                child: ChessboardWidget(
                  engine: _session.engine,
                  theme: theme,
                  isFlipped: _puzzle.solverColor == PieceColor.black,
                  selectedSquare: _selectedSquare ?? _hintSquare,
                  legalMovesForSelected: _legalMoves,
                  lastMove: _session.lastMove,
                  mistakeSquare: _wrongSquare,
                  onSquareTapped: _onSquareTapped,
                  onPieceDropped: _onPieceDropped,
                ),
              ),
              const SizedBox(height: 14),
              if (_feedback == _Feedback.solved) _buildSolvedCard() else _buildHelpButtons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildObjectiveCard() {
    String? rewardText;
    if (_isToday) {
      if (_rewardAlreadyTaken) {
        rewardText = 'Claimed';
      } else if (_revealedBeforeSolve) {
        rewardText = 'No reward';
      } else {
        rewardText = '+${DailyPuzzleService.rewardCoins}';
      }
    }
    final claimed = rewardText == 'Claimed';
    final chipColor = claimed ? _green : (_revealedBeforeSolve ? Colors.white54 : _gold);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _green.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _green.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: const Icon(Icons.extension, color: _green, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _puzzle.title,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: i < _puzzle.difficulty ? _gold : Colors.white24,
                      ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _puzzle.subtitle,
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (rewardText != null)
            Container(
              key: const Key('puzzle_reward_chip'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: chipColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(claimed ? Icons.check_circle : Icons.monetization_on, size: 13, color: chipColor),
                  const SizedBox(width: 4),
                  Text(
                    rewardText,
                    style: TextStyle(color: chipColor, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    late final String text;
    late final Color color;
    late final IconData icon;
    switch (_feedback) {
      case _Feedback.opponentMoving:
        text = '${_puzzle.solverColor == PieceColor.white ? 'Black' : 'White'} is moving...';
        color = Colors.white60;
        icon = Icons.hourglass_top_rounded;
        break;
      case _Feedback.yourTurn:
        text = _hintSquare != null ? 'Hint: move the highlighted piece' : 'Your move as ${_puzzle.sideName}';
        color = Colors.white;
        icon = Icons.touch_app_rounded;
        break;
      case _Feedback.correct:
        text = 'Good move! Keep going';
        color = _green;
        icon = Icons.check_circle_rounded;
        break;
      case _Feedback.wrong:
        text = 'Not that one. Try again';
        color = Colors.redAccent;
        icon = Icons.cancel_rounded;
        break;
      case _Feedback.solved:
        text = _session.solutionShown ? 'That was the solution' : 'Solved!';
        color = _session.solutionShown ? _gold : _green;
        icon = Icons.emoji_events_rounded;
        break;
    }
    return Container(
      key: const Key('puzzle_status'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpButtons() {
    final canAct = _session.isPlayersTurn;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: canAct ? _showHint : null,
            icon: const Icon(Icons.lightbulb_outline, size: 18),
            label: const Text('Hint'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _gold,
              side: BorderSide(color: _gold.withValues(alpha: 0.6)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _session.opponentHasMoved ? _showSolution : null,
            icon: const Icon(Icons.visibility_outlined, size: 18),
            label: const Text('Solution'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white24),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSolvedCard() {
    final reward = _reward;
    final streak = reward?.streak ?? _service.progress.streakOn(_service.today);
    final solvedClean = !_session.solutionShown;
    final String message;
    if (!_isToday) {
      message = 'Nice work.';
    } else if (!solvedClean && reward == null) {
      message = 'Play it again from the start to solve it yourself.';
    } else if (reward == null) {
      message = 'Saving your result...';
    } else if (reward.isPaid) {
      message = 'You earned +${reward.coins} coins and +${reward.xp} XP.';
    } else if (_revealedBeforeSolve) {
      message = 'No coins today because the solution was shown. A new puzzle comes tomorrow.';
    } else {
      message = "You already have today's reward. A new puzzle comes tomorrow.";
    }
    final accent = solvedClean ? _green : _gold;

    return Container(
      key: const Key('puzzle_solved_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent, width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(solvedClean ? Icons.check_circle : Icons.visibility, color: accent, size: 28),
              const SizedBox(width: 8),
              Text(
                solvedClean ? 'Puzzle solved!' : 'Solution shown',
                style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13)),
          if (_isToday) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 6,
              children: [
                if (streak > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.local_fire_department, color: Color(0xFFFF7F50), size: 18),
                      const SizedBox(width: 4),
                      Text(
                        streak == 1 ? '1 day streak' : '$streak day streak',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule, color: Colors.white60, size: 16),
                    const SizedBox(width: 4),
                    Text('Next puzzle in ${_timeToNextPuzzle()}',
                        style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                  ],
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _restart,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Play again'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Back to home', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
