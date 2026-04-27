import Foundation

struct MarkdownTextCleaningService: TextCleaningService {
    func clean(_ capturedText: CapturedText) -> CleanedText {
        var text = capturedText.rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        text = replaceCodeBlocks(in: text)
        text = text.replacingMatches(pattern: #"!\[([^\]]*)\]\(([^)]+)\)"#, with: "$1")
        text = text.replacingMatches(pattern: #"\[([^\]]+)\]\(([^)]+)\)"#, with: "$1")
        text = text.replacingMatches(pattern: #"`([^`]+)`"#, with: "$1")
        text = text.replacingMatches(pattern: #"(?m)^\s{0,3}#{1,6}\s*"#, with: "")
        text = text.replacingMatches(pattern: #"(?m)^\s*>\s?"#, with: "")
        text = text.replacingMatches(pattern: #"(?m)^\s*[-*•◦▪]+\s+"#, with: "")
        text = text.replacingMatches(pattern: #"(?m)^\s*\d+\.\s+"#, with: "")
        text = text.replacingMatches(pattern: #"(?m)^\s*[-*]\s+\[(?: |x|X)\]\s*"#, with: "")
        text = text.replacingMatches(pattern: #"\*\*([^*]+)\*\*"#, with: "$1")
        text = text.replacingMatches(pattern: #"__([^_]+)__"#, with: "$1")
        text = text.replacingMatches(pattern: #"(?<!\*)\*([^*\n]+)\*(?!\*)"#, with: "$1")
        text = text.replacingMatches(pattern: #"(?<!_)_([^_\n]+)_(?!_)"#, with: "$1")
        text = text.replacingMatches(pattern: #"https?://\S+"#, with: "")
        text = text.replacingMatches(pattern: #"\[\d+(?:,\s*\d+)*\]"#, with: "")
        text = text.replacingMatches(pattern: #"【[^】]+】"#, with: "")
        text = text.replacingMatches(pattern: #"(?m)^\s*[\-_=]{3,}\s*$"#, with: "")
        text = text.replacingMatches(pattern: #"\(\s*Source:.*?\)"#, with: "", options: [.caseInsensitive])
        text = text.replacingMatches(pattern: #"\n\s*\n"#, with: "\n\n")
        text = String(text.filter { !$0.shouldDropForSpeech })
        text = normalizeLines(in: text)
        text = text.condensedWhitespace()

        return CleanedText(
            original: capturedText.rawText,
            spokenText: text
        )
    }

    private func replaceCodeBlocks(in text: String) -> String {
        text.replacingMatches(
            pattern: #"(?s)```.*?```"#,
            with: "\nCode example omitted.\n"
        )
    }

    private func normalizeLines(in text: String) -> String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let rebuilt = lines.map { rawLine -> String in
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else {
                return "\n"
            }

            if line.hasSuffix(".") || line.hasSuffix("!") || line.hasSuffix("?") || line.hasSuffix(":") {
                return line
            }

            return line + "."
        }
        .joined(separator: " ")

        return rebuilt
            .replacingMatches(pattern: #"\s+\."#, with: ".")
            .replacingMatches(pattern: #"\.\s+\."#, with: ".")
            .replacingMatches(pattern: #"\n+"#, with: " ")
    }
}
