export function evaluateCalculatorExpression(raw: string): number {
  const cleaned = raw
    .replace(/\./g, "")
    .replace(/,/g, ".")
    .replace(/×/g, "*")
    .replace(/÷/g, "/")
    .replace(/\s+/g, "");
  if (!cleaned) return 0;

  // Tokenize numbers and basic operators safely without eval()
  const tokens: string[] = [];
  let numBuf = "";
  for (let i = 0; i < cleaned.length; i++) {
    const ch = cleaned[i];
    if ((ch >= "0" && ch <= "9") || ch === ".") {
      numBuf += ch;
    } else if (["+", "-", "*", "/"].includes(ch)) {
      if (numBuf) {
        tokens.push(numBuf);
        numBuf = "";
      }
      if (tokens.length > 0 && !["+", "-", "*", "/"].includes(tokens[tokens.length - 1])) {
        tokens.push(ch);
      }
    }
  }
  if (numBuf) tokens.push(numBuf);
  while (tokens.length > 0 && ["+", "-", "*", "/"].includes(tokens[tokens.length - 1])) {
    tokens.pop();
  }
  if (tokens.length === 0) return 0;

  // Precedence pass 1: * and /
  const pass1: (number | string)[] = [];
  let i = 0;
  while (i < tokens.length) {
    const tok = tokens[i];
    if (tok === "*" || tok === "/") {
      const prev = Number(pass1.pop() ?? 0);
      const next = Number(tokens[i + 1] ?? 0);
      if (tok === "*") pass1.push(prev * next);
      else pass1.push(next === 0 ? 0 : prev / next);
      i += 2;
    } else if (tok === "+" || tok === "-") {
      pass1.push(tok);
      i += 1;
    } else {
      pass1.push(Number(tok) || 0);
      i += 1;
    }
  }

  // Precedence pass 2: + and -
  let total = Number(pass1[0] ?? 0);
  for (let j = 1; j < pass1.length; j += 2) {
    const op = pass1[j];
    const rhs = Number(pass1[j + 1] ?? 0);
    if (op === "+") total += rhs;
    else if (op === "-") total -= rhs;
  }
  if (!Number.isFinite(total)) return 0;
  return Math.max(0, Math.round(total));
}
