import Foundation

public struct MathEvaluator: Sendable {
    public static func evaluate(_ input: String) -> MathResult? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200 else { return nil }

        let normalized = preprocess(trimmed)
        guard let tokens = tokenize(normalized), !tokens.isEmpty else { return nil }

        var parser = Parser(tokens: tokens)
        guard let value = parser.parseExpression(),
              parser.isAtEnd,
              parser.hasOperation,
              value.isFinite,
              !value.isNaN else {
            return nil
        }

        let cleaned = cleanFloatingNoise(value)
        guard let raw = formatRaw(cleaned), let formatted = formatDisplay(cleaned) else {
            return nil
        }

        return MathResult(
            expression: trimmed,
            formattedValue: formatted,
            rawValue: raw
        )
    }

    // MARK: - Preprocessing

    private static func preprocess(_ input: String) -> String {
        var s = input
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "–", with: "-")

        // Support "15% of 240" -> "(15 / 100) * (240)"
        if let regex = try? NSRegularExpression(
            pattern: #"(\d+(?:\.\d+)?)\s*%\s+of\s+(.+)"#,
            options: [.caseInsensitive]
        ) {
            let range = NSRange(s.startIndex..<s.endIndex, in: s)
            if let match = regex.firstMatch(in: s, options: [], range: range),
               match.range == range,
               let r1 = Range(match.range(at: 1), in: s),
               let r2 = Range(match.range(at: 2), in: s) {
                s = "(\(s[r1]) / 100) * (\(s[r2]))"
            }
        }

        return s
    }

    // MARK: - Tokenizer

    private enum Token: Equatable {
        case number(Double)
        case identifier(String)
        case plus
        case minus
        case multiply
        case divide
        case percent
        case power
        case leftParen
        case rightParen
        case comma
    }

    private static func tokenize(_ input: String) -> [Token]? {
        let chars = Array(input)
        var idx = 0
        var tokens: [Token] = []

        while idx < chars.count {
            let ch = chars[idx]

            if ch.isWhitespace {
                idx += 1
                continue
            }

            if ch.isNumber || (ch == "." && idx + 1 < chars.count && chars[idx + 1].isNumber) {
                let start = idx
                var hasDot = false
                while idx < chars.count && (chars[idx].isNumber || (!hasDot && chars[idx] == ".")) {
                    if chars[idx] == "." { hasDot = true }
                    idx += 1
                }
                // Scientific notation e.g. 1e6 or 2.5e-3
                if idx < chars.count && (chars[idx] == "e" || chars[idx] == "E") {
                    let expStart = idx
                    idx += 1
                    if idx < chars.count && (chars[idx] == "+" || chars[idx] == "-") {
                        idx += 1
                    }
                    let digitsStart = idx
                    while idx < chars.count && chars[idx].isNumber {
                        idx += 1
                    }
                    if idx == digitsStart {
                        // Not valid scientific notation; backtrack before 'e'
                        idx = expStart
                    }
                }
                let numStr = String(chars[start..<idx])
                guard let value = Double(numStr) else { return nil }
                tokens.append(.number(value))
                continue
            }

            if ch.isLetter {
                let start = idx
                while idx < chars.count && (chars[idx].isLetter || chars[idx].isNumber) {
                    idx += 1
                }
                let ident = String(chars[start..<idx]).lowercased()
                tokens.append(.identifier(ident))
                continue
            }

            switch ch {
            case "+": tokens.append(.plus)
            case "-": tokens.append(.minus)
            case "*": tokens.append(.multiply)
            case "/": tokens.append(.divide)
            case "%": tokens.append(.percent)
            case "^": tokens.append(.power)
            case "(": tokens.append(.leftParen)
            case ")": tokens.append(.rightParen)
            case ",": tokens.append(.comma)
            default:
                return nil
            }
            idx += 1
        }

        return tokens
    }

    // MARK: - Recursive-Descent Parser

    private struct Parser {
        let tokens: [Token]
        var index: Int = 0
        var hasOperation: Bool = false

        var isAtEnd: Bool { index >= tokens.count }
        var current: Token? { isAtEnd ? nil : tokens[index] }

        mutating func advance() {
            index += 1
        }

        // expr := term (('+' | '-') term)*
        mutating func parseExpression() -> Double? {
            guard var left = parseTerm() else { return nil }

            while let tok = current {
                switch tok {
                case .plus:
                    hasOperation = true
                    advance()
                    guard let (right, isPct) = parseTermWithPercentFlag() else { return nil }
                    left = isPct ? left + (left * right) : left + right
                case .minus:
                    hasOperation = true
                    advance()
                    guard let (right, isPct) = parseTermWithPercentFlag() else { return nil }
                    left = isPct ? left - (left * right) : left - right
                default:
                    return left
                }
            }
            return left
        }

        private mutating func parseTermWithPercentFlag() -> (Double, Bool)? {
            let startIdx = index
            guard let val = parseTerm() else { return nil }
            // True when term was a simple percentage like "10%" (2 tokens: number + percent)
            let isSimplePercent = (index == startIdx + 2)
                && isNumber(tokens[startIdx])
                && tokens[startIdx + 1] == .percent
            return (val, isSimplePercent)
        }

        private func isNumber(_ token: Token) -> Bool {
            if case .number = token { return true }
            return false
        }

        // term := unary (('*' | '/' | '%' | implicit '*') unary)*
        mutating func parseTerm() -> Double? {
            guard var left = parseUnary() else { return nil }

            while let tok = current {
                switch tok {
                case .multiply:
                    hasOperation = true
                    advance()
                    guard let right = parseUnary() else { return nil }
                    left *= right
                case .divide:
                    hasOperation = true
                    advance()
                    guard let right = parseUnary(), right != 0 else { return nil }
                    left /= right
                case .percent:
                    // Modulo if followed by another operand, otherwise already consumed as postfix %
                    advance()
                    hasOperation = true
                    if let next = current, startsPrimary(next) {
                        guard let right = parseUnary(), right != 0 else { return nil }
                        left = left.truncatingRemainder(dividingBy: right)
                    } else {
                        left /= 100.0
                    }
                case .leftParen, .identifier:
                    // Implicit multiplication e.g. 2(3+4) or 2pi
                    hasOperation = true
                    guard let right = parseUnary() else { return nil }
                    left *= right
                default:
                    return left
                }
            }
            return left
        }

        // unary := ('+' | '-') unary | power
        mutating func parseUnary() -> Double? {
            if current == .plus {
                advance()
                return parseUnary()
            }
            if current == .minus {
                hasOperation = true
                advance()
                guard let val = parseUnary() else { return nil }
                return -val
            }
            return parsePower()
        }

        // power := postfix ('^' unary)?
        mutating func parsePower() -> Double? {
            guard let base = parsePostfix() else { return nil }
            if current == .power {
                hasOperation = true
                advance()
                guard let exp = parseUnary() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        // postfix := primary ('%' when not modulo)?
        mutating func parsePostfix() -> Double? {
            guard var val = parsePrimary() else { return nil }
            if current == .percent {
                // Only treat as postfix percent if NOT followed by a primary (otherwise modulo)
                let nextIdx = index + 1
                let nextStartsPrimary = nextIdx < tokens.count && startsPrimary(tokens[nextIdx])
                if !nextStartsPrimary {
                    hasOperation = true
                    advance()
                    val /= 100.0
                }
            }
            return val
        }

        private func startsPrimary(_ token: Token) -> Bool {
            switch token {
            case .number, .identifier, .leftParen:
                return true
            default:
                return false
            }
        }

        // primary := number | identifier ('(' args ')')? | '(' expr ')'
        mutating func parsePrimary() -> Double? {
            guard let tok = current else { return nil }

            switch tok {
            case .number(let n):
                advance()
                return n

            case .leftParen:
                advance()
                guard let inner = parseExpression(), current == .rightParen else { return nil }
                advance()
                return inner

            case .identifier(let name):
                advance()
                if current == .leftParen {
                    advance()
                    var args: [Double] = []
                    if current != .rightParen {
                        while true {
                            guard let arg = parseExpression() else { return nil }
                            args.append(arg)
                            if current == .comma {
                                advance()
                            } else {
                                break
                            }
                        }
                    }
                    guard current == .rightParen else { return nil }
                    advance()
                    hasOperation = true
                    return applyFunction(name, args: args)
                }

                // Constants
                switch name {
                case "pi":
                    hasOperation = true
                    return Double.pi
                case "e":
                    // Only treat lone "e" as Euler's number if part of a larger expression
                    return M_E
                default:
                    return nil
                }

            default:
                return nil
            }
        }

        private func applyFunction(_ name: String, args: [Double]) -> Double? {
            switch (name, args.count) {
            case ("sqrt", 1): return args[0] >= 0 ? sqrt(args[0]) : nil
            case ("abs", 1): return abs(args[0])
            case ("sin", 1): return sin(args[0])
            case ("cos", 1): return cos(args[0])
            case ("tan", 1): return tan(args[0])
            case ("log", 1), ("log10", 1): return args[0] > 0 ? log10(args[0]) : nil
            case ("ln", 1): return args[0] > 0 ? log(args[0]) : nil
            case ("round", 1): return Foundation.round(args[0])
            case ("floor", 1): return Foundation.floor(args[0])
            case ("ceil", 1): return Foundation.ceil(args[0])
            case ("pow", 2): return pow(args[0], args[1])
            case ("min", 2...): return args.min()
            case ("max", 2...): return args.max()
            default: return nil
            }
        }
    }

    // MARK: - Formatting

    private static func cleanFloatingNoise(_ value: Double) -> Double {
        if abs(value) < 1e-12 { return 0 }
        // Round to 12 significant digits to eliminate IEEE-754 artifacts like 0.30000000000000004
        let magnitude = floor(log10(abs(value)))
        let scale = pow(10.0, 11.0 - magnitude)
        if scale.isFinite && scale > 0 {
            let rounded = (value * scale).rounded() / scale
            if rounded.isFinite {
                return rounded
            }
        }
        return value
    }

    private static func formatRaw(_ value: Double) -> String? {
        if abs(value) >= 1e15 || (value != 0 && abs(value) < 1e-9) {
            return String(format: "%.6g", value)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 10
        return formatter.string(from: NSNumber(value: value))
    }

    private static func formatDisplay(_ value: Double) -> String? {
        if abs(value) >= 1e15 || (value != 0 && abs(value) < 1e-9) {
            return String(format: "%.6g", value)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 10
        return formatter.string(from: NSNumber(value: value))
    }
}
