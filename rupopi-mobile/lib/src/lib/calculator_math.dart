/// Pure calculator helper for the Pinterest-inspired inline arithmetic keypad
/// (supports chained +, -, *, / expressions like "143000 × 2").
class CalculatorMath {
  CalculatorMath._();

  static double? evaluate(String expression) {
    final cleaned = expression
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(' ', '')
        .replaceAll(',', '');

    if (cleaned.isEmpty) return 0;

    final tokenRegex = RegExp(r'(\d+(?:\.\d+)?|[+\-*/])');
    final tokens = tokenRegex.allMatches(cleaned).map((m) => m.group(0)!).toList();
    if (tokens.isEmpty) return null;

    // Strip trailing operator for live preview
    while (tokens.isNotEmpty && _isOp(tokens.last)) {
      tokens.removeLast();
    }
    if (tokens.isEmpty) return 0;

    // Pass 1: * and /
    final reduced = <String>[];
    var i = 0;
    while (i < tokens.length) {
      final token = tokens[i];
      if ((token == '*' || token == '/') &&
          reduced.isNotEmpty &&
          i + 1 < tokens.length) {
        final left = double.tryParse(reduced.removeLast());
        final right = double.tryParse(tokens[i + 1]);
        if (left == null || right == null) return null;
        if (token == '/' && right == 0) return null;
        final res = token == '*' ? left * right : left / right;
        reduced.add(res.toString());
        i += 2;
      } else {
        reduced.add(token);
        i += 1;
      }
    }

    // Pass 2: + and -
    final firstVal = double.tryParse(reduced.first);
    if (firstVal == null) return null;
    double total = firstVal;

    for (var j = 1; j < reduced.length - 1; j += 2) {
      final op = reduced[j];
      final rhs = double.tryParse(reduced[j + 1]);
      if (rhs == null) return null;
      if (op == '+') total += rhs;
      if (op == '-') total -= rhs;
    }

    return total < 0 ? 0 : total;
  }

  static bool hasOperator(String expression) {
    return expression.contains('+') ||
        expression.contains('−') ||
        expression.contains('-') ||
        expression.contains('×') ||
        expression.contains('*') ||
        expression.contains('÷') ||
        expression.contains('/');
  }

  static bool _isOp(String s) => s == '+' || s == '-' || s == '*' || s == '/';
}
