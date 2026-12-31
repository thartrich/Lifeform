import Foundation

extension String {
    /// Apple Intelligence likes a dash, whatever it's told. In its replies a
    /// dash becomes a period, and "5–6" becomes "5 to 6". Only ever used on
    /// what the model wrote, never on someone's own words.
    var withoutDashes: String {
        let dashes: Set<Character> = ["—", "–", "―"]
        // A hyphen with a space each side is standing in for one.
        let text = Array(replacingOccurrences(of: " -- ", with: "—").replacingOccurrences(of: " - ", with: "—").replacingOccurrences(of: "--", with: "—"))
        var result = ""
        var startsSentence = false
        var index = 0
        while index < text.count {
            let character = text[index]
            guard dashes.contains(character) else {
                if startsSentence, character.isWhitespace { index += 1; continue }
                result += startsSentence ? character.uppercased() : String(character)
                startsSentence = false
                index += 1
                continue
            }
            index += 1
            if index < text.count, index > 1, text[index - 2].isNumber, text[index].isNumber { result += " to "; continue }
            while let last = result.last, last.isWhitespace || ",;:".contains(last) { result.removeLast() }
            // Nothing before it, or nothing after it.
            guard let last = result.last else { continue }
            if !".!?".contains(last) { result += "." }
            guard text[index...].contains(where: { !$0.isWhitespace && !dashes.contains($0) }) else { break }
            result += " "
            startsSentence = true
        }
        return result
    }
}
