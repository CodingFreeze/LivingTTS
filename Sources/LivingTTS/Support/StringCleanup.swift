import Foundation

extension String {
    func replacingMatches(
        pattern: String,
        with template: String,
        options: NSRegularExpression.Options = []
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return self
        }

        let range = NSRange(startIndex..<endIndex, in: self)
        return regex.stringByReplacingMatches(in: self, range: range, withTemplate: template)
    }

    func condensedWhitespace() -> String {
        replacingMatches(pattern: #"[ \t]+"#, with: " ")
            .replacingMatches(pattern: #"\n{3,}"#, with: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension Character {
    var shouldDropForSpeech: Bool {
        unicodeScalars.allSatisfy { scalar in
            scalar.properties.isEmojiPresentation || scalar.properties.generalCategory == .otherSymbol
        }
    }
}
