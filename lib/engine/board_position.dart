import 'chess_piece.dart';

class Square {
  final int file; // 0 to 7 (a to h)
  final int rank; // 0 to 7 (1 to 8)

  const Square(this.file, this.rank)
      : assert(file >= 0 && file <= 7, 'File must be between 0 and 7'),
        assert(rank >= 0 && rank <= 7, 'Rank must be between 0 and 7');

  static const String _files = 'abcdefgh';

  String get algebraic => '${_files[file]}${rank + 1}';

  static Square fromAlgebraic(String alg) {
    if (alg.length != 2) {
      throw ArgumentError('Invalid algebraic notation: $alg');
    }
    final file = _files.indexOf(alg[0].toLowerCase());
    final rank = int.parse(alg[1]) - 1;
    if (file < 0 || file > 7 || rank < 0 || rank > 7) {
      throw ArgumentError('Coordinates out of range: $alg');
    }
    return Square(file, rank);
  }

  int get index => rank * 8 + file;

  static Square fromIndex(int index) {
    return Square(index % 8, index ~/ 8);
  }

  bool get isLightSquare => (file + rank) % 2 != 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Square && runtimeType == other.runtimeType && file == other.file && rank == other.rank;

  @override
  int get hashCode => file.hashCode ^ rank.hashCode;

  @override
  String toString() => algebraic;
}

class Move {
  final Square from;
  final Square to;
  final PieceType? promotion;
  final bool isEnPassant;
  final bool isCastle;
  final ChessPiece? capturedPiece;
  final String? san;

  const Move({
    required this.from,
    required this.to,
    this.promotion,
    this.isEnPassant = false,
    this.isCastle = false,
    this.capturedPiece,
    this.san,
  });

  bool get isCapture => capturedPiece != null || isEnPassant;

  Move copyWith({
    Square? from,
    Square? to,
    PieceType? promotion,
    bool? isEnPassant,
    bool? isCastle,
    ChessPiece? capturedPiece,
    String? san,
  }) {
    return Move(
      from: from ?? this.from,
      to: to ?? this.to,
      promotion: promotion ?? this.promotion,
      isEnPassant: isEnPassant ?? this.isEnPassant,
      isCastle: isCastle ?? this.isCastle,
      capturedPiece: capturedPiece ?? this.capturedPiece,
      san: san ?? this.san,
    );
  }

  String get uci {
    final promoStr = promotion != null ? () {
      switch (promotion!) {
        case PieceType.queen:
          return 'q';
        case PieceType.rook:
          return 'r';
        case PieceType.bishop:
          return 'b';
        case PieceType.knight:
          return 'n';
        default:
          return '';
      }
    }() : '';
    return '${from.algebraic}${to.algebraic}$promoStr';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Move &&
          runtimeType == other.runtimeType &&
          from == other.from &&
          to == other.to &&
          promotion == other.promotion;

  @override
  int get hashCode => from.hashCode ^ to.hashCode ^ (promotion?.hashCode ?? 0);

  @override
  String toString() => san ?? uci;
}
