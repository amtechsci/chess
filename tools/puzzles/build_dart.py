"""Pick puzzles from generator output and write lib/puzzles/puzzle_data.dart.

Usage: python3 build_dart.py OUT.dart MAX IN1.jsonl [IN2.jsonl ...]
See README.md in this folder.
"""
import json
import random
import sys

import chess


def load(paths):
    seen, out = set(), []
    for p in paths:
        for line in open(p):
            line = line.strip()
            if not line:
                continue
            r = json.loads(line)
            b = chess.Board(r["fen"])
            ok = True
            for u in r["moves"]:
                m = chess.Move.from_uci(u)
                if m not in b.legal_moves:
                    ok = False
                    break
                b.push(m)
            if not ok or len(r["moves"]) % 2 != 0:
                continue
            if r["kind"] == "mate" and not b.is_checkmate():
                continue
            key = chess.Board(r["fen"]).board_fen()
            if key in seen:
                continue
            seen.add(key)
            out.append(r)
    return out


def main():
    out_path, limit, paths = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    rng = random.Random(2026)
    pool = load(paths)
    rng.shuffle(pool)
    mates = [p for p in pool if p["kind"] == "mate"]
    longer = [p for p in pool if p["kind"] != "mate" and p["solverMoves"] >= 2]
    one = [p for p in pool if p["kind"] != "mate" and p["solverMoves"] == 1]
    # Quiet moves and checks are more interesting than plain captures.
    one.sort(key=lambda p: (p["firstIsCapture"] and not p["firstIsCheck"], p["firstIsCapture"]))
    # Easy one-movers make up about a quarter; mates and longer lines the rest.
    deep = mates + longer
    rng.shuffle(deep)
    n_one = min(len(one), max(limit // 4, limit - len(deep)))
    chosen = deep[: limit - n_one] + one[:n_one]
    rng.shuffle(chosen)

    lines = [
        "// GENERATED FILE. Do not edit by hand.",
        "//",
        "// Puzzles made for this game by playing Stockfish 16 against itself and",
        "// keeping positions where one side blunders and the other has a single",
        "// clearly best reply, checked again at a deeper search. They are this",
        "// project's own work, so no outside licence applies.",
        "//",
        "// Format follows Lichess puzzles: `fen` is the position before the",
        "// opponent's move, and `moves` starts with that move (UCI).",
        "",
        "import 'chess_puzzle.dart';",
        "",
        "const List<ChessPuzzle> kDailyPuzzles = [",
    ]
    for i, p in enumerate(chosen, start=1):
        kind = {"mate": "PuzzleKind.mate", "material": "PuzzleKind.material", "advantage": "PuzzleKind.advantage"}[p["kind"]]
        moves = ", ".join(f"'{m}'" for m in p["moves"])
        mate = f", mateIn: {p['mateIn']}" if p["kind"] == "mate" else ""
        lines.append(f"  ChessPuzzle(id: {i}, fen: '{p['fen']}', moves: [{moves}], kind: {kind}{mate}),")
    lines.append("];")
    open(out_path, "w").write("\n".join(lines) + "\n")
    kinds = {}
    for p in chosen:
        k = (p["kind"], p["solverMoves"])
        kinds[k] = kinds.get(k, 0) + 1
    print(len(pool), "valid;", len(chosen), "chosen;", sorted(kinds.items()))


if __name__ == "__main__":
    main()
