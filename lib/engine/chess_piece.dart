enum PieceType {
  pawn,
  knight,
  bishop,
  rook,
  queen,
  king,
}

enum PieceColor {
  white,
  black;

  PieceColor get opposite => this == PieceColor.white ? PieceColor.black : PieceColor.white;
}

class ChessPiece {
  final PieceType type;
  final PieceColor color;

  const ChessPiece({
    required this.type,
    required this.color,
  });

  bool get isWhite => color == PieceColor.white;
  bool get isBlack => color == PieceColor.black;

  int get baseValue {
    switch (type) {
      case PieceType.pawn:
        return 100;
      case PieceType.knight:
        return 320;
      case PieceType.bishop:
        return 330;
      case PieceType.rook:
        return 500;
      case PieceType.queen:
        return 900;
      case PieceType.king:
        return 20000;
    }
  }

  String get notationLetter {
    switch (type) {
      case PieceType.pawn:
        return '';
      case PieceType.knight:
        return 'N';
      case PieceType.bishop:
        return 'B';
      case PieceType.rook:
        return 'R';
      case PieceType.queen:
        return 'Q';
      case PieceType.king:
        return 'K';
    }
  }

  String get fenChar {
    final char = () {
      switch (type) {
        case PieceType.pawn:
          return 'p';
        case PieceType.knight:
          return 'n';
        case PieceType.bishop:
          return 'b';
        case PieceType.rook:
          return 'r';
        case PieceType.queen:
          return 'q';
        case PieceType.king:
          return 'k';
      }
    }();
    return isWhite ? char.toUpperCase() : char;
  }

  static ChessPiece? fromFenChar(String char) {
    if (char.length != 1) return null;
    final isUpper = char == char.toUpperCase();
    final color = isUpper ? PieceColor.white : PieceColor.black;
    switch (char.toLowerCase()) {
      case 'p':
        return ChessPiece(type: PieceType.pawn, color: color);
      case 'n':
        return ChessPiece(type: PieceType.knight, color: color);
      case 'b':
        return ChessPiece(type: PieceType.bishop, color: color);
      case 'r':
        return ChessPiece(type: PieceType.rook, color: color);
      case 'q':
        return ChessPiece(type: PieceType.queen, color: color);
      case 'k':
        return ChessPiece(type: PieceType.king, color: color);
      default:
        return null;
    }
  }

  String get symbol {
    switch (type) {
      case PieceType.pawn:
        return isWhite ? '♙' : '♟';
      case PieceType.knight:
        return isWhite ? '♘' : '♞';
      case PieceType.bishop:
        return isWhite ? '♗' : '♝';
      case PieceType.rook:
        return isWhite ? '♖' : '♜';
      case PieceType.queen:
        return isWhite ? '♕' : '♛';
      case PieceType.king:
        return isWhite ? '♔' : '♚';
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChessPiece &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          color == other.color;

  @override
  int get hashCode => type.hashCode ^ color.hashCode;

  @override
  String toString() => '$color $type';
}
