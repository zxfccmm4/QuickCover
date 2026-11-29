import CoreGraphics
import Foundation

/// Maps a semantic substring (from NER, FoundationModels, or custom dictionaries) back to an exact
/// NFKC scalar range inside a `TextLine` and produces its tightly-cropped pixel quad.
enum SubstringQuadMapper {

    /// Finds `substring` inside `lineText` (which is normalized with `TextRuleMatcher.reading(of:)`),
    /// returning the matching scalar range inside `TextRuleMatcher.reading(of: lineText).text`.
    static func scalarRange(of substring: String, in lineText: String) -> Range<Int>? {
        let target = TextRuleMatcher.reading(of: substring).text.trimmingCharacters(in: .whitespacesAndNewlines)
        let reading = TextRuleMatcher.reading(of: lineText).text
        let lineScalars = Array(reading.unicodeScalars)
        let targetScalars = Array(target.unicodeScalars)
        guard !targetScalars.isEmpty, !lineScalars.isEmpty else { return nil }

        // 1. Exact substring match (case-sensitive, then case-insensitive).
        if let range = reading.range(of: target) ?? reading.range(of: target, options: .caseInsensitive) {
            let start = reading.unicodeScalars.distance(from: reading.startIndex, to: range.lowerBound)
            let end = reading.unicodeScalars.distance(from: reading.startIndex, to: range.upperBound)
            if end > start { return start..<end }
        }

        // 2. Whitespace-collapsed match (handles OCR spaces inserted inside Chinese names/addresses).
        var collapsedLine: [Unicode.Scalar] = []
        var lineMap: [Int] = []
        for (i, s) in lineScalars.enumerated() where !s.properties.isWhitespace {
            collapsedLine.append(s)
            lineMap.append(i)
        }
        let collapsedTarget = targetScalars.filter { !$0.properties.isWhitespace }
        guard !collapsedTarget.isEmpty, collapsedTarget.count <= collapsedLine.count else { return nil }

        let foldedLine = collapsedLine.map { Character($0).lowercased() }
        let foldedTarget = collapsedTarget.map { Character($0).lowercased() }
        for startIdx in 0...(foldedLine.count - foldedTarget.count) {
            if Array(foldedLine[startIdx..<(startIdx + foldedTarget.count)]) == foldedTarget {
                let origStart = lineMap[startIdx]
                let origEnd = lineMap[startIdx + foldedTarget.count - 1] + 1
                return origStart..<origEnd
            }
        }

        // 3. Bounded 1-character typo tolerance when target length >= 4 (handles minor LLM/correction drift).
        if foldedTarget.count >= 4 {
            for startIdx in 0...(foldedLine.count - foldedTarget.count) {
                var mismatches = 0
                for k in 0..<foldedTarget.count {
                    if foldedLine[startIdx + k] != foldedTarget[k] {
                        mismatches += 1
                        if mismatches > 1 { break }
                    }
                }
                if mismatches <= 1 {
                    let origStart = lineMap[startIdx]
                    let origEnd = lineMap[startIdx + foldedTarget.count - 1] + 1
                    return origStart..<origEnd
                }
            }
        }

        return nil
    }

    /// Computes a full-resolution upright quad for `range` in `line`, falling back cleanly if needed.
    static func quad(for range: Range<Int>, in line: TextLine, rule: TextRule?, allLines: [TextLine], image: CGImage? = nil) -> [CGPoint] {
        Recognizer.substringQuad(for: range, in: line, rule: rule, allLines: allLines, image: image)
    }
}
