import Foundation

/// Fast, rule-based cleanup of dictation on this Mac, for when no AI polish runs.
/// It only removes things it can identify safely: filler sounds, a trailing "you know",
/// and self-corrections where both sides are the same kind of word ("Thursday, no wait, Friday").
enum TextCleanup {
    private static let fillers: Set<String> = ["um", "umm", "uh", "uhh", "uhm", "erm", "hmm", "mm"]
    private static let correctionMarkers: [[String]] = [["no", "wait"], ["wait", "no"], ["i", "mean"], ["no", "sorry"], ["sorry"], ["or", "rather"]]
    private static let youKnowBlockers: Set<String> = ["do", "did", "don't", "didn't", "if", "what", "how", "as", "would", "will", "could", "whether", "let", "i", "we", "they", "you", "to"]

    private static let weekdays: Set<String> = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "today", "tomorrow", "tonight", "yesterday"]
    private static let months: Set<String> = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"]
    private static let numberWords: Set<String> = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety", "hundred", "thousand", "million", "noon", "midnight", "half", "once", "twice"]

    static func clean(_ text: String) -> String {
        var tokens = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard !tokens.isEmpty else { return text }
        let startedCapitalised = tokens[0].first?.isUppercase == true

        removeSelfCorrections(&tokens)
        removeFillers(&tokens)

        guard !tokens.isEmpty else { return text }
        var result = tokens.joined(separator: " ")
        if startedCapitalised, let first = result.first, first.isLowercase {
            result = first.uppercased() + result.dropFirst()
        }
        return result
    }

    private static func norm(_ token: String) -> String {
        token.lowercased().trimmingCharacters(in: CharacterSet.punctuationCharacters.subtracting(CharacterSet(charactersIn: "'")))
    }

    private static func endsSentence(_ token: String) -> Bool {
        guard let last = token.last else { return false }
        return ".?!".contains(last)
    }

    private enum Kind { case day, month, number }

    private static func kind(_ token: String) -> Kind? {
        let word = norm(token)
        if weekdays.contains(word) { return .day }
        if months.contains(word) { return .month }
        if numberWords.contains(word) { return .number }
        if word.range(of: #"^\$?\d+([:.,]\d+)*(am|pm|st|nd|rd|th|k|%)?$"#, options: .regularExpression) != nil { return .number }
        return nil
    }

    /// "three times, no wait, make it five times" → "five times": drops the earlier value through the
    /// marker, but only when a same-kind word sits just before the marker and just after it.
    private static func removeSelfCorrections(_ tokens: inout [String]) {
        var index = 0
        while index < tokens.count {
            guard let marker = correctionMarkers.first(where: { marker in
                index + marker.count <= tokens.count && (0..<marker.count).allSatisfy { norm(tokens[index + $0]) == marker[$0] }
            }) else { index += 1; continue }
            let afterMarker = index + marker.count
            guard let next = (afterMarker..<min(afterMarker + 3, tokens.count)).first(where: { kind(tokens[$0]) != nil }),
                  let nextKind = kind(tokens[next]),
                  let previous = stride(from: index - 1, through: max(0, index - 4), by: -1).first(where: { kind(tokens[$0]) == nextKind }),
                  !(previous..<index).contains(where: { endsSentence(tokens[$0]) && $0 < index - 1 })
            else { index += 1; continue }
            let wasSentenceStart = previous == 0 || endsSentence(tokens[previous - 1])
            tokens.removeSubrange(previous..<next)
            if wasSentenceStart, previous < tokens.count {
                tokens[previous] = tokens[previous].prefix(1).uppercased() + tokens[previous].dropFirst()
            }
            index = previous + 1
        }
    }

    private static func removeFillers(_ tokens: inout [String]) {
        var index = 0
        while index < tokens.count {
            let word = norm(tokens[index])
            var removeCount = 0
            if fillers.contains(word) {
                removeCount = 1
            } else if word == "you", index + 1 < tokens.count, norm(tokens[index + 1]) == "know",
                      index + 2 == tokens.count || tokens[index + 1].last.map({ ",.?!".contains($0) }) == true,
                      index == 0 || !youKnowBlockers.contains(norm(tokens[index - 1])) {
                removeCount = 2
            }
            guard removeCount > 0 else { index += 1; continue }

            let removed = tokens[index + removeCount - 1]
            let wasSentenceStart = index == 0 || endsSentence(tokens[index - 1])
            tokens.removeSubrange(index..<(index + removeCount))
            // Keep a sentence end that the filler carried ("ship it, you know." → "ship it."),
            // and drop the comma pair around a mid-sentence filler ("should, uh, ship" → "should ship").
            if removed.last == ",", index > 0, index < tokens.count, tokens[index - 1].last == "," {
                tokens[index - 1].removeLast()
            } else if let last = removed.last, ".?!".contains(last), index > 0 {
                tokens[index - 1] = tokens[index - 1].trimmingCharacters(in: CharacterSet(charactersIn: ",;")) + String(last)
            } else if index > 0, index == tokens.count {
                tokens[index - 1] = tokens[index - 1].trimmingCharacters(in: CharacterSet(charactersIn: ",;"))
            }
            if wasSentenceStart, index < tokens.count {
                tokens[index] = tokens[index].prefix(1).uppercased() + tokens[index].dropFirst()
            }
        }
    }
}
