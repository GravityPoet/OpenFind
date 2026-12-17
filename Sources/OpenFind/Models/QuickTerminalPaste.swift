import Foundation

/// Translate line breaks only in the visible editor. TerminalCommand and
/// the bridge continue to reject raw multiline input from every source.
enum QuickTerminalPaste: Equatable {
    case ordinary
    case unsupported
    case replace(String, lines: Int)

    static func plan(
        current: String, range: NSRange, replacement: String,
        prefix: String = QuickTerminalPrefix.load()
    ) -> Self {
        guard let selection = Range(range, in: current) else { return .unsupported }
        let before = current[..<selection.lowerBound]
        let after = current[selection.upperBound...]
        let query = String(before) + replacement + after
        guard QuickTerminalPrefix.matches(query, prefix: prefix) else {
            // AppKit would turn a line break after the letter into the
            // explicit space that opts into terminal mode.
            if query.dropFirst().first?.isNewline == true,
               QuickTerminalPrefix.matches(String(query.prefix(1)) + " ", prefix: prefix) {
                return .unsupported
            }
            return .ordinary
        }

        let body = query.dropFirst(2)
        guard body.utf8.count <= TerminalCommand.maxUTF8Count,
              body.allSatisfy({ !$0.isNewline || $0 == "\n" || $0 == "\r" || $0 == "\r\n" })
        else { return .unsupported }

        let lines = body.split(whereSeparator: \.isNewline)
            .filter { !$0.allSatisfy(\.isWhitespace) }
        var joined = ""
        for (index, line) in lines.enumerated() {
            let isLast = index == lines.count - 1
            guard let separator = separator(after: line, isLast: isLast) else { return .unsupported }
            joined += line
            if !isLast { joined += separator }
        }

        let result = String(query.prefix(2)) + joined
        guard (joined.isEmpty || TerminalCommand(input: joined) != nil),
              result.hasPrefix(before), result.hasSuffix(after),
              result.count >= before.count + after.count else { return .unsupported }
        let insertion = result.dropFirst(before.count).dropLast(after.count)
        return .replace(String(insertion), lines: lines.count)
    }

    /// Only join simple lines. Quoted newlines, here-documents and
    /// continued shell statements cannot be split into separate commands.
    private static func separator(after line: Substring, isLast: Bool) -> String? {
        var quote: Character?
        var escaped = false
        var lastOperator: Character?
        for character in line {
            if escaped {
                escaped = false
                lastOperator = nil
                continue
            }
            if character == "\\", quote != "'" {
                escaped = true
                continue
            }
            if let open = quote {
                if character == open { quote = nil }
                continue
            }
            if character.isWhitespace { continue }
            switch character {
            case "'", "\"":
                quote = character
                lastOperator = nil
            case "#", "\u{60}", "(", ")", "{", "}": return nil
            case "<" where lastOperator == "<": return nil
            case "<", ">", "|", "&", ";": lastOperator = character
            default: lastOperator = nil
            }
        }
        guard quote == nil, !escaped, lastOperator != "<", lastOperator != ">" else { return nil }
        if isLast, lastOperator == "|" || lastOperator == "&" { return nil }
        return lastOperator == nil ? "; " : " "
    }
}
