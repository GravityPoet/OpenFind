import Foundation

/// Deterministic arithmetic, scientific function, and base-conversion parser for launcher expressions.
enum QuickCalculator {
    private enum OutputBase {
        case decimal
        case hex
        case binary
        case octal
    }

    private static let maxDepth = 64
    private static let maxExactInteger = 9_007_199_254_740_991.0 // 2^53 - 1

    static func shouldEvaluateInCombinedSearch(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("0x") || lower.hasPrefix("0b") || lower.hasPrefix("0o") {
            return true
        }
        if splitBaseConversion(trimmed).base != nil {
            return true
        }
        return trimmed.contains(where: { "+-*/%^()×÷−–—＋＊／％＾（）".contains($0) })
    }

    static func evaluate(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.utf8.count <= 512 else { return nil }
        let normalized = normalize(trimmed)
        let (expression, targetBase) = splitBaseConversion(normalized)
        guard !expression.isEmpty else { return nil }

        var parser = Parser(characters: Array(expression))
        guard let rawValue = parser.parseExpression(depth: 0),
              parser.isAtEnd,
              rawValue.isFinite else { return nil }
        let value = rawValue == 0 ? 0.0 : rawValue

        if let targetBase {
            return formatInteger(value, base: targetBase)
        }
        return String(format: "%.12g", value)
    }

    private static func normalize(_ input: String) -> String {
        var output = String()
        output.reserveCapacity(input.count)
        for ch in input {
            switch ch {
            case "×", "＊": output.append("*")
            case "÷", "／": output.append("/")
            case "−", "–", "—", "－": output.append("-")
            case "＋": output.append("+")
            case "％": output.append("%")
            case "＾": output.append("^")
            case "（": output.append("(")
            case "）": output.append(")")
            case "，": output.append(",")
            default: output.append(ch)
            }
        }
        return output
    }

    private static func splitBaseConversion(_ input: String) -> (expression: String, base: OutputBase?) {
        let suffixes: [(String, OutputBase)] = [
            (" in hex", .hex), (" to hex", .hex),
            (" in bin", .binary), (" to bin", .binary),
            (" in oct", .octal), (" to oct", .octal),
            (" in dec", .decimal), (" to dec", .decimal),
        ]
        let lower = input.lowercased()
        for (suffix, base) in suffixes where lower.hasSuffix(suffix) {
            let prefix = input.dropLast(suffix.count).trimmingCharacters(in: .whitespaces)
            if !prefix.isEmpty {
                return (prefix, base)
            }
        }
        return (input, nil)
    }

    private static func formatInteger(_ value: Double, base: OutputBase) -> String? {
        guard value.rounded(.towardZero) == value, abs(value) <= maxExactInteger else { return nil }
        let negative = value < 0
        let magnitude = UInt64(abs(value))
        let sign = negative ? "-" : ""
        switch base {
        case .decimal:
            return sign + String(magnitude)
        case .hex:
            return sign + "0x" + String(magnitude, radix: 16, uppercase: true)
        case .binary:
            return sign + "0b" + String(magnitude, radix: 2)
        case .octal:
            return sign + "0o" + String(magnitude, radix: 8)
        }
    }

    private struct Parser {
        let characters: [Character]
        var index = 0
        var isAtEnd: Bool {
            var cursor = index
            while cursor < characters.count, characters[cursor].isWhitespace { cursor += 1 }
            return cursor >= characters.count
        }

        mutating func parseExpression(depth: Int) -> Double? {
            guard depth < QuickCalculator.maxDepth,
                  var value = parseTerm(depth: depth + 1) else { return nil }
            while let op = consumeOperator(["+", "-"]) {
                guard let rhs = parseTerm(depth: depth + 1) else { return nil }
                value = op == "+" ? value + rhs : value - rhs
            }
            return value
        }

        mutating func parseTerm(depth: Int) -> Double? {
            guard depth < QuickCalculator.maxDepth,
                  var value = parseUnary(depth: depth + 1) else { return nil }
            while let op = consumeOperator(["*", "/", "%"]) {
                guard let rhs = parseUnary(depth: depth + 1),
                      (op != "/" && op != "%" || rhs != 0) else { return nil }
                switch op {
                case "*": value *= rhs
                case "/": value /= rhs
                default: value.formTruncatingRemainder(dividingBy: rhs)
                }
            }
            return value
        }

        mutating func parseUnary(depth: Int) -> Double? {
            guard depth < QuickCalculator.maxDepth else { return nil }
            skipWhitespace()
            if consume("+") { return parseUnary(depth: depth + 1) }
            if consume("-") { return parseUnary(depth: depth + 1).map(-) }
            return parsePower(depth: depth + 1)
        }

        mutating func parsePower(depth: Int) -> Double? {
            guard depth < QuickCalculator.maxDepth,
                  let base = parsePostfix(depth: depth + 1) else { return nil }
            if consumePowerOperator() {
                guard let exponent = parseUnary(depth: depth + 1) else { return nil }
                return Foundation.pow(base, exponent)
            }
            return base
        }

        mutating func parsePostfix(depth: Int) -> Double? {
            guard var value = parsePrimary(depth: depth + 1) else { return nil }
            while isPostfixPercent() {
                _ = consume("%")
                value /= 100.0
            }
            return value
        }

        mutating func parsePrimary(depth: Int) -> Double? {
            guard depth < QuickCalculator.maxDepth else { return nil }
            skipWhitespace()
            if consume("(") {
                guard let value = parseExpression(depth: depth + 1), consume(")") else { return nil }
                return value
            }
            guard index < characters.count else { return nil }
            let current = characters[index]
            if current.isNumber || current == "." {
                return parseNumber()
            }
            if isIdentifierStart(current) {
                return parseIdentifierOrFunction(depth: depth + 1)
            }
            return nil
        }

        private mutating func parseNumber() -> Double? {
            let start = index
            if characters[index] == "0", index + 1 < characters.count {
                let prefix = characters[index + 1].lowercased()
                if prefix == "x" || prefix == "b" || prefix == "o" {
                    let radix = prefix == "x" ? 16 : (prefix == "b" ? 2 : 8)
                    index += 2
                    let digitStart = index
                    while index < characters.count, isDigit(characters[index], radix: radix) {
                        index += 1
                    }
                    guard index > digitStart else { return nil }
                    if index < characters.count,
                       characters[index].isLetter || characters[index].isNumber || characters[index] == "." {
                        return nil
                    }
                    let token = String(characters[digitStart..<index]).replacingOccurrences(of: "_", with: "")
                    guard !token.isEmpty, let integer = UInt64(token, radix: radix) else { return nil }
                    return Double(integer)
                }
            }
            var dotCount = 0
            while index < characters.count {
                let ch = characters[index]
                if ch.isNumber {
                    index += 1
                } else if ch == "." {
                    dotCount += 1
                    if dotCount > 1 { return nil }
                    index += 1
                } else {
                    break
                }
            }
            guard index > start else { return nil }
            // Optional scientific notation exponent (e.g., 1.5e-3)
            let savedIndex = index
            if index < characters.count, characters[index] == "e" || characters[index] == "E" {
                var cursor = index + 1
                if cursor < characters.count, characters[cursor] == "+" || characters[cursor] == "-" {
                    cursor += 1
                }
                let expStart = cursor
                while cursor < characters.count, characters[cursor].isNumber { cursor += 1 }
                if cursor > expStart {
                    index = cursor
                } else {
                    index = savedIndex
                }
            }
            return Double(String(characters[start..<index]))
        }

        private mutating func parseIdentifierOrFunction(depth: Int) -> Double? {
            let start = index
            while index < characters.count, isIdentifierBody(characters[index]) { index += 1 }
            let name = String(characters[start..<index]).lowercased()
            skipWhitespace()
            if consume("(") {
                var args: [Double] = []
                skipWhitespace()
                if !consume(")") {
                    while true {
                        guard let arg = parseExpression(depth: depth + 1) else { return nil }
                        args.append(arg)
                        if consume(",") { continue }
                        guard consume(")") else { return nil }
                        break
                    }
                }
                return evaluateFunction(name, args: args)
            }
            switch name {
            case "pi", "π": return Double.pi
            case "e": return M_E
            case "tau", "τ": return 2.0 * Double.pi
            default: return nil
            }
        }

        private func evaluateFunction(_ name: String, args: [Double]) -> Double? {
            switch name {
            case "sqrt": guard args.count == 1 else { return nil }; return Foundation.sqrt(args[0])
            case "abs": guard args.count == 1 else { return nil }; return Swift.abs(args[0])
            case "round": guard args.count == 1 else { return nil }; return args[0].rounded()
            case "floor": guard args.count == 1 else { return nil }; return Foundation.floor(args[0])
            case "ceil": guard args.count == 1 else { return nil }; return Foundation.ceil(args[0])
            case "sin": guard args.count == 1 else { return nil }; return Foundation.sin(args[0])
            case "cos": guard args.count == 1 else { return nil }; return Foundation.cos(args[0])
            case "tan": guard args.count == 1 else { return nil }; return Foundation.tan(args[0])
            case "asin": guard args.count == 1 else { return nil }; return Foundation.asin(args[0])
            case "acos": guard args.count == 1 else { return nil }; return Foundation.acos(args[0])
            case "atan": guard args.count == 1 else { return nil }; return Foundation.atan(args[0])
            case "ln": guard args.count == 1 else { return nil }; return Foundation.log(args[0])
            case "log", "log10": guard args.count == 1 else { return nil }; return Foundation.log10(args[0])
            case "log2": guard args.count == 1 else { return nil }; return Foundation.log2(args[0])
            case "exp": guard args.count == 1 else { return nil }; return Foundation.exp(args[0])
            case "pow": guard args.count == 2 else { return nil }; return Foundation.pow(args[0], args[1])
            case "min": return args.min()
            case "max": return args.max()
            default: return nil
            }
        }

        private mutating func consumePowerOperator() -> Bool {
            skipWhitespace()
            guard index < characters.count else { return false }
            if characters[index] == "^" {
                index += 1
                return true
            }
            if characters[index] == "*", index + 1 < characters.count, characters[index + 1] == "*" {
                index += 2
                return true
            }
            return false
        }

        private mutating func isPostfixPercent() -> Bool {
            skipWhitespace()
            guard index < characters.count, characters[index] == "%" else { return false }
            var lookahead = index + 1
            while lookahead < characters.count, characters[lookahead].isWhitespace { lookahead += 1 }
            guard lookahead < characters.count else { return true }
            let next = characters[lookahead]
            return next == ")" || next == "," || next == "+" || next == "-"
                || next == "*" || next == "/" || next == "^" || next == "%"
        }

        private func isIdentifierStart(_ ch: Character) -> Bool {
            ch.isLetter || ch == "π" || ch == "τ"
        }

        private func isIdentifierBody(_ ch: Character) -> Bool {
            ch.isLetter || ch.isNumber || ch == "π" || ch == "τ"
        }

        private func isDigit(_ ch: Character, radix: Int) -> Bool {
            if ch == "_" { return true }
            switch radix {
            case 2: return ch == "0" || ch == "1"
            case 8: return ("0"..."7").contains(ch)
            case 16: return ch.isHexDigit
            default: return ch.isNumber
            }
        }

        mutating func consume(_ character: Character) -> Bool {
            skipWhitespace()
            guard index < characters.count, characters[index] == character else { return false }
            index += 1
            return true
        }

        mutating func consumeOperator(_ operators: [Character]) -> Character? {
            skipWhitespace()
            guard index < characters.count, operators.contains(characters[index]) else { return nil }
            defer { index += 1 }
            return characters[index]
        }

        mutating func skipWhitespace() {
            while index < characters.count && characters[index].isWhitespace { index += 1 }
        }
    }
}
