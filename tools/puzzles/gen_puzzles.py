"""Generate chess puzzles from Stockfish self-play.

Each worker plays semi-random games with Stockfish, then looks for the moment
one side blunders into a position where the other side has a single clearly
best move. The solution line keeps going while each of the solver's moves is
the only good one. Output is one JSON object per line.

Usage: python3 gen_puzzles.py OUT.jsonl SEED GAMES
"""
import json
import os
import random
import sys

import chess
import chess.engine

SF = os.environ.get("STOCKFISH", "stockfish")
PLAY_LIMIT = chess.engine.Limit(depth=8)
ANALYSE_LIMIT = chess.engine.Limit(depth=16)
DEEP_LIMIT = chess.engine.Limit(depth=20)
MATE_SCORE = 100000


def cp(score, pov):
    return score.pov(pov).score(mate_score=MATE_SCORE)


def analyse(eng, board, limit, multipv=2):
    infos = eng.analyse(board, limit, multipv=multipv)
    return [(i["pv"][0], i["score"], i["pv"]) for i in infos if i.get("pv")]


def is_only_move(lines, pov):
    """True if the best move clearly beats every alternative for `pov`."""
    best_move, best_score, _ = lines[0]
    best = cp(best_score, pov)
    if len(lines) == 1:
        return best >= 200
    second = cp(lines[1][1], pov)
    if best_score.pov(pov).is_mate() and best_score.pov(pov).mate() > 0:
        s2 = lines[1][1].pov(pov)
        # Another mate is fine only if it is clearly slower.
        if s2.is_mate() and s2.mate() > 0:
            return s2.mate() >= best_score.pov(pov).mate() + 2
        return True
    return best >= 250 and best - second >= 250


def material(board, color):
    vals = {chess.PAWN: 1, chess.KNIGHT: 3, chess.BISHOP: 3, chess.ROOK: 5, chess.QUEEN: 9}
    return sum(len(board.pieces(p, color)) * v for p, v in vals.items())


def build_line(eng, board, solver):
    """Return list of uci moves (solver, reply, solver, ...) ending on a solver move."""
    line = []
    b = board.copy()
    mate_target = None
    for step in range(8):
        lines = analyse(eng, b, ANALYSE_LIMIT)
        if not lines:
            break
        if not is_only_move(lines, solver):
            break
        mv, score, _ = lines[0]
        s = score.pov(solver)
        if step == 0 and s.is_mate():
            mate_target = s.mate()
        line.append(mv.uci())
        b.push(mv)
        if b.is_checkmate():
            return line, mate_target, b
        # Non-mate puzzles stop after 3 solver moves.
        if mate_target is None and len(line) >= 5:
            break
        reply = analyse(eng, b, ANALYSE_LIMIT, multipv=1)
        if not reply:
            break
        rmv = reply[0][0]
        b.push(rmv)
        line.append(rmv.uci())
    # Trim to end on a solver move.
    if len(line) % 2 == 0:
        line = line[:-1]
        b.pop()
    return line, mate_target, b


def play_and_mine(eng, rng, out, seen):
    board = chess.Board()
    found = 0
    prev = None  # (fen_before, blunder, mover_best_before)
    while not board.is_game_over() and board.ply() < 160 and found < 3:
        lines = analyse(eng, board, PLAY_LIMIT, multipv=4)
        if not lines:
            break
        mover = board.turn
        best = cp(lines[0][1], mover)
        if prev is not None and board.ply() >= 14:
            fen_before, blunder, prev_best = prev
            before_for_solver = -prev_best
            top = lines[0][1].pov(mover)
            mate_case = (top.is_mate() and 0 < top.mate() <= 4 and before_for_solver < MATE_SCORE - 1000)
            swing_case = best >= 250 and best - before_for_solver >= 250 and before_for_solver <= 150
            if (mate_case or swing_case) and is_only_move(lines[:2], mover):
                if try_puzzle(eng, board, fen_before, blunder, seen, out):
                    found += 1
        # Choose a move: usually a decent one, sometimes a mistake.
        if board.ply() < 8:
            choice = rng.choice(lines[: min(4, len(lines))])
        elif rng.random() < 0.25 and len(lines) > 1:
            choice = rng.choice(lines[1:])
        else:
            good = [l for l in lines if best - cp(l[1], mover) <= 60]
            choice = rng.choice(good)
        prev = (board.fen(), choice[0], best)
        board.push(choice[0])


def try_puzzle(eng, board, fen_before, blunder, seen, out):
    solver = board.turn
    key = board.board_fen()
    if key in seen:
        return False
    deep = analyse(eng, board, ANALYSE_LIMIT)
    if not deep or cp(deep[0][1], solver) < 250 or not is_only_move(deep, solver):
        return False
    line, mate_n, end_board = build_line(eng, board, solver)
    if not line:
        return False
    conf = analyse(eng, board, DEEP_LIMIT)
    if not conf or conf[0][0].uci() != line[0] or not is_only_move(conf, solver):
        return False
    gain = (material(end_board, solver) - material(end_board, not solver)) - (
        material(board, solver) - material(board, not solver)
    )
    if end_board.is_checkmate():
        kind = "mate"
    elif gain >= 2:
        kind = "material"
    else:
        kind = "advantage"
        end_eval = analyse(eng, end_board, ANALYSE_LIMIT, multipv=1)
        if not end_eval or cp(end_eval[0][1], solver) < 400:
            return False
    seen.add(key)
    first = chess.Move.from_uci(line[0])
    rec = {
        "fen": fen_before,
        "moves": [blunder.uci()] + line,
        "kind": kind,
        "mateIn": (len(line) + 1) // 2 if kind == "mate" else None,
        "solverMoves": (len(line) + 1) // 2,
        "firstIsCapture": board.is_capture(first),
        "firstIsCheck": board.gives_check(first),
        "ply": board.ply(),
    }
    out.write(json.dumps(rec) + "\n")
    out.flush()
    return True


def main():
    out_path, seed, games = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    rng = random.Random(seed)
    eng = chess.engine.SimpleEngine.popen_uci(SF)
    eng.configure({"Threads": 1, "Hash": 64})
    seen = set()
    with open(out_path, "a") as out:
        for g in range(games):
            try:
                play_and_mine(eng, rng, out, seen)
            except chess.engine.EngineTerminatedError:
                eng = chess.engine.SimpleEngine.popen_uci(SF)
            print(f"game {g} done", flush=True)
    eng.quit()


if __name__ == "__main__":
    main()
