# Daily puzzle set

`lib/puzzles/puzzle_data.dart` holds one puzzle per day for a year. The game
picks the puzzle by calendar date, so everyone gets the same puzzle on the
same day, and the set starts again after the last one.

The puzzles were made for this game with Stockfish 16 and these two scripts,
so they are the project's own and need no outside licence.

- `gen_puzzles.py` plays Stockfish against itself with deliberate mistakes.
  When one side blunders and the other has a single clearly best reply
  (checked again at a deeper search), it saves the position and the line.
- `build_dart.py` checks every line with python-chess, removes repeats, mixes
  mates, longer combinations and one-move tactics, and writes the Dart file.

To make a new set (needs `pip install chess` and Stockfish on the PATH):

```sh
for i in 1 2 3 4; do python3 gen_puzzles.py out$i.jsonl $i 700 & done; wait
python3 build_dart.py ../../lib/puzzles/puzzle_data.dart 365 out*.jsonl
```

Changing the order of the list changes which puzzle falls on which date, so
add new puzzles at the end.
