import AppKit
import ApplicationServices

struct LearnedCorrection: Identifiable, Codable, Equatable {
    var id: String { heard.lowercased() }
    let heard: String
    let correct: String
}

/// Learns spelling fixes from the user's edits to pasted dictation and applies them to later
/// transcripts. Field text is held in memory only until the edit is checked; only the
/// corrected word pairs are saved.
@MainActor
@Observable
final class VocabularyManager {
    private(set) var corrections: [LearnedCorrection] = []

    private struct PendingEdit {
        let element: AXUIElement
        let before: String
        let pasted: String
    }
    private var pending: PendingEdit?
    private var checkTask: Task<Void, Never>?

    init() {
        guard let data = UserDefaults.standard.data(forKey: "learnedCorrections"),
              let decoded = try? JSONDecoder().decode([LearnedCorrection].self, from: data)
        else { return }
        corrections = decoded
    }

    var learnedTerms: [String] { corrections.map(\.correct) }

    func add(heard: String, correct: String) {
        let heard = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        let correct = correct.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !heard.isEmpty, !correct.isEmpty, heard != correct else { return }
        corrections.removeAll { $0.id == heard.lowercased() }
        corrections.append(LearnedCorrection(heard: heard, correct: correct))
        save()
    }

    func remove(_ correction: LearnedCorrection) {
        corrections.removeAll { $0.id == correction.id }
        save()
    }

    /// Replaces each learned mishearing, as a whole word or phrase, ignoring case.
    func apply(to text: String) -> String {
        var result = text
        for correction in corrections.sorted(by: { $0.heard.count > $1.heard.count }) {
            let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: correction.heard) + "(?![\\p{L}\\p{N}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: NSRegularExpression.escapedTemplate(for: correction.correct)
            )
        }
        return result
    }

    /// Remembers what was pasted into a field, then checks for edits on the next dictation or after 20 seconds.
    func watch(element: AXUIElement, before: String, pasted: String) {
        checkPendingEdit()
        pending = PendingEdit(element: element, before: before, pasted: pasted)
        checkTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled else { return }
            self?.checkPendingEdit()
        }
    }

    func checkPendingEdit() {
        checkTask?.cancel()
        checkTask = nil
        guard let edit = pending else { return }
        pending = nil
        guard let now = PasteService.textValue(of: edit.element) else { return }
        for (heard, correct) in Self.learnedCorrections(before: edit.before, after: now, pasted: edit.pasted) {
            add(heard: heard, correct: correct)
        }
    }

    // MARK: - Edit detection

    /// The word swaps the user made inside the pasted text, kept only when they look like
    /// names or terms. Returns nothing when the edit is a rewrite rather than a fix.
    static func learnedCorrections(before: String, after: String, pasted: String) -> [(String, String)] {
        guard after != before else { return [] }
        let edited = insertedRegion(before: before, after: after)
        guard edited != pasted else { return [] }

        let old = words(pasted)
        let new = words(edited)
        guard !old.isEmpty, !new.isEmpty, old.count <= 400, new.count <= 400 else { return [] }

        let hunks = diffHunks(old, new)
        let changedOld = hunks.reduce(0) { $0 + $1.old.count }
        guard !hunks.isEmpty, hunks.count <= 3, Double(changedOld) <= Double(old.count) * 0.4 else { return [] }

        return hunks.compactMap { hunk in
            guard (1...3).contains(hunk.old.count), (1...3).contains(hunk.new.count) else { return nil }
            let heard = hunk.old.joined(separator: " ")
            let correct = hunk.new.joined(separator: " ")
            guard heard != correct, looksLikeTerm(correct, replacing: heard) else { return nil }
            return (heard, correct)
        }
    }

    /// What now sits where the paste went: `after` minus the text shared with `before` at both ends.
    static func insertedRegion(before: String, after: String) -> String {
        let b = Array(before), a = Array(after)
        var prefix = 0
        while prefix < b.count, prefix < a.count, b[prefix] == a[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < b.count - prefix, suffix < a.count - prefix, b[b.count - 1 - suffix] == a[a.count - 1 - suffix] { suffix += 1 }
        return String(a[prefix..<(a.count - suffix)]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func words(_ text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace }).map {
            $0.trimmingCharacters(in: CharacterSet.punctuationCharacters.subtracting(CharacterSet(charactersIn: "./-_")))
                .trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
        }.filter { !$0.isEmpty }
    }

    private static func diffHunks(_ old: [String], _ new: [String]) -> [(old: [String], new: [String])] {
        let n = old.count, m = new.count
        var lcs = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in stride(from: n - 1, through: 0, by: -1) {
            for j in stride(from: m - 1, through: 0, by: -1) {
                lcs[i][j] = old[i] == new[j] ? lcs[i + 1][j + 1] + 1 : max(lcs[i + 1][j], lcs[i][j + 1])
            }
        }
        var hunks: [(old: [String], new: [String])] = []
        var current: (old: [String], new: [String]) = ([], [])
        var i = 0, j = 0
        func flush() {
            if !current.old.isEmpty || !current.new.isEmpty { hunks.append(current) }
            current = ([], [])
        }
        while i < n || j < m {
            if i < n, j < m, old[i] == new[j] {
                flush(); i += 1; j += 1
            } else if j < m, i == n || lcs[i][j + 1] >= lcs[i + 1][j] {
                current.new.append(new[j]); j += 1
            } else {
                current.old.append(old[i]); i += 1
            }
        }
        flush()
        return hunks
    }

    /// A replacement worth remembering: a name, acronym or identifier, or a misheard non-word
    /// replaced by a capitalised term. Swaps between ordinary words and grammar tweaks don't count.
    private static func looksLikeTerm(_ correct: String, replacing heard: String) -> Bool {
        let c = correct.lowercased(), h = heard.lowercased()
        if c != h, c.hasPrefix(h) || h.hasPrefix(c) { return false }
        let checker = NSSpellChecker.shared
        // English only: with several system languages enabled, almost any string is a word somewhere.
        func isWord(_ token: String) -> Bool {
            checker.checkSpelling(of: token, startingAt: 0, language: "en", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
        }
        let correctTokens = correct.split(separator: " ").map(String.init)
        let shaped = correctTokens.contains { token in
            token.dropFirst().contains { $0.isUppercase } || token.contains { $0.isNumber } || token.contains { "._-/".contains($0) }
        }
        let unknownTerm = correctTokens.contains { !isWord($0.lowercased()) }
        let fixedNonWord = heard.split(separator: " ").contains { !isWord(String($0).lowercased()) }
            && correctTokens.contains { $0.first?.isUppercase == true }
        return shaped || unknownTerm || fixedNonWord
    }

    private func save() {
        if let data = try? JSONEncoder().encode(corrections) {
            UserDefaults.standard.set(data, forKey: "learnedCorrections")
        }
    }
}
