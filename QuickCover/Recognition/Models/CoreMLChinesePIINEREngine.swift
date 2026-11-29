import CoreML
import Foundation

/// Pure Swift WordPiece tokenizer compatible with BERT/RoBERTa Chinese NER vocabularies (`vocab.txt`),
/// maintaining exact character-to-scalar range alignment for precise substring redaction.
struct WordPieceTokenizer: Sendable {

    struct TokenizedInput: Equatable, Sendable {
        let inputIDs: [Int32]
        let attentionMask: [Int32]
        /// Maps each token index to its scalar range in `TextRuleMatcher.reading(of: text).text`, or nil for `[CLS]/[SEP]/[PAD]`.
        let scalarRanges: [Range<Int>?]
    }

    private let vocab: [String: Int32]
    private let clsID: Int32
    private let sepID: Int32
    private let unkID: Int32
    private let padID: Int32

    init(vocabText: String) {
        var map: [String: Int32] = [:]
        for (idx, line) in vocabText.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let token = String(line)
            if !token.isEmpty {
                map[token] = Int32(idx)
            }
        }
        self.vocab = map
        self.clsID = map["[CLS]"] ?? 101
        self.sepID = map["[SEP]"] ?? 102
        self.unkID = map["[UNK]"] ?? 100
        self.padID = map["[PAD]"] ?? 0
    }

    func tokenize(_ rawText: String, maxLength: Int = 128) -> TokenizedInput {
        let reading = TextRuleMatcher.reading(of: rawText).text
        let scalars = Array(reading.unicodeScalars)

        var ids: [Int32] = [clsID]
        var mask: [Int32] = [1]
        var ranges: [Range<Int>?] = [nil]

        var i = 0
        while i < scalars.count, ids.count < maxLength - 1 {
            let s = scalars[i]
            if s.properties.isWhitespace {
                i += 1
                continue
            }

            if Self.isCJK(s) || Self.isPunctuation(s) {
                let ch = String(s).lowercased()
                ids.append(vocab[ch] ?? unkID)
                mask.append(1)
                ranges.append(i..<(i + 1))
                i += 1
                continue
            }

            // Group contiguous non-whitespace, non-CJK, non-punctuation ASCII/Latin run into one word, then WordPiece split.
            var j = i + 1
            while j < scalars.count, !scalars[j].properties.isWhitespace,
                  !Self.isCJK(scalars[j]), !Self.isPunctuation(scalars[j]) {
                j += 1
            }

            let wordScalars = Array(scalars[i..<j])
            let lowered = String(String.UnicodeScalarView(wordScalars)).lowercased()
            let pieces = wordPieceSplit(lowered, baseScalarOffset: i)
            for (tokenID, range) in pieces {
                guard ids.count < maxLength - 1 else { break }
                ids.append(tokenID)
                mask.append(1)
                ranges.append(range)
            }
            i = j
        }

        ids.append(sepID)
        mask.append(1)
        ranges.append(nil)

        while ids.count < maxLength {
            ids.append(padID)
            mask.append(0)
            ranges.append(nil)
        }

        return TokenizedInput(inputIDs: ids, attentionMask: mask, scalarRanges: ranges)
    }

    private func wordPieceSplit(_ word: String, baseScalarOffset: Int) -> [(Int32, Range<Int>)] {
        let chars = Array(word.unicodeScalars)
        let n = chars.count
        guard n > 0 else { return [] }
        if n > 48 {
            return [(unkID, baseScalarOffset..<(baseScalarOffset + n))]
        }

        var output: [(Int32, Range<Int>)] = []
        var start = 0
        while start < n {
            var end = n
            var matchedID: Int32?
            while start < end {
                let sub = String(String.UnicodeScalarView(chars[start..<end]))
                let key = start == 0 ? sub : "##" + sub
                if let id = vocab[key] {
                    matchedID = id
                    break
                }
                end -= 1
            }
            guard let matchedID else {
                return [(unkID, baseScalarOffset..<(baseScalarOffset + n))]
            }
            output.append((matchedID, (baseScalarOffset + start)..<(baseScalarOffset + end)))
            start = end
        }
        return output
    }

    private static func isCJK(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF,
             0x3040...0x30FF, 0xAC00...0xD7AF: true
        default: false
        }
    }

    private static func isPunctuation(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation,
             .initialPunctuation, .finalPunctuation, .otherPunctuation,
             .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol:
            return true
        default:
            return false
        }
    }
}

/// CoreML Chinese PII Named Entity Recognition engine (Milestone 2 on-demand ~45 MB pack).
/// Runs 100% locally on Apple Neural Engine / CPU and emits substring-level `SemanticFinding`s.
final class CoreMLChinesePIINEREngine: OnDevicePIINERProtocol, @unchecked Sendable {

    private let modelDirectory: URL
    private let maxLength = 128
    private let lock = NSLock()
    private var model: MLModel?
    private var tokenizer: WordPieceTokenizer?
    private var labels: [Int: String]?

    init(modelDirectory: URL) {
        self.modelDirectory = modelDirectory
    }

    func releaseCachedModel() {
        lock.lock()
        model = nil
        tokenizer = nil
        labels = nil
        lock.unlock()
    }

    func detectEntities(in lines: [TextLine], layout: LayoutContext) async -> [AppleIntelligenceAdvisor.SemanticFinding] {
        guard let (mlModel, tok, labelMap) = loadAssets() else { return [] }
        var findings: [AppleIntelligenceAdvisor.SemanticFinding] = []

        for (lineIdx, line) in lines.enumerated() {
            let trimmed = line.semanticText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 2 else { continue }

            let encoded = tok.tokenize(line.text, maxLength: maxLength)
            guard let inputIDsArray = makeInt32Array(encoded.inputIDs),
                  let maskArray = makeInt32Array(encoded.attentionMask),
                  let provider = try? MLDictionaryFeatureProvider(dictionary: [
                    "input_ids": inputIDsArray,
                    "attention_mask": maskArray,
                  ]),
                  let out = try? await mlModel.prediction(from: provider),
                  let outName = mlModel.modelDescription.outputDescriptionsByName.keys.first,
                  let logits = out.featureValue(for: outName)?.multiArrayValue else {
                continue
            }

            let shape = logits.shape.map(\.intValue)
            guard shape.count >= 3, shape[1] >= maxLength else { continue }
            let numLabels = shape[2]

            var tagIDs: [Int] = []
            var confidences: [Float] = []
            tagIDs.reserveCapacity(maxLength)
            confidences.reserveCapacity(maxLength)

            for t in 0..<maxLength {
                var bestIdx = 0
                var bestVal = -Float.infinity
                for c in 0..<numLabels {
                    let val = logits[[0, NSNumber(value: t), NSNumber(value: c)] as [NSNumber]].floatValue
                    if val > bestVal {
                        bestVal = val
                        bestIdx = c
                    }
                }
                var expSum: Float = 0
                for c in 0..<numLabels {
                    let val = logits[[0, NSNumber(value: t), NSNumber(value: c)] as [NSNumber]].floatValue
                    expSum += expf(val - bestVal)
                }
                tagIDs.append(bestIdx)
                confidences.append(expSum > 0 ? 1.0 / expSum : 0.5)
            }

            let decoded = Self.decodeSpans(
                tagIDs: tagIDs,
                confidences: confidences,
                labels: labelMap,
                tokenRanges: encoded.scalarRanges,
                lineIndex: lineIdx,
                lineText: line.text,
                layout: layout
            )
            findings.append(contentsOf: decoded)
        }

        return findings
    }

    /// Decodes CLUENER / BIO / BIOES token predictions into exact `SemanticFinding` spans.
    static func decodeSpans(
        tagIDs: [Int],
        confidences: [Float],
        labels: [Int: String],
        tokenRanges: [Range<Int>?],
        lineIndex: Int,
        lineText: String,
        layout: LayoutContext
    ) -> [AppleIntelligenceAdvisor.SemanticFinding] {
        let reading = TextRuleMatcher.reading(of: lineText).text
        let scalars = Array(reading.unicodeScalars)
        guard !scalars.isEmpty else { return [] }

        var results: [AppleIntelligenceAdvisor.SemanticFinding] = []
        var currentRule: TextRule?
        var currentStart: Int?
        var currentEnd: Int?
        var probSum: Float = 0
        var tokenCount = 0

        func flushSpan() {
            guard let rule = currentRule, let start = currentStart, let end = currentEnd,
                  end > start, end <= scalars.count else {
                currentRule = nil; currentStart = nil; currentEnd = nil; probSum = 0; tokenCount = 0
                return
            }
            let text = String(String.UnicodeScalarView(scalars[start..<end])).trimmingCharacters(in: .whitespacesAndNewlines)
            let avgProb = tokenCount > 0 ? probSum / Float(tokenCount) : 0
            if text.count >= 2 && avgProb >= 0.50 {
                let role = layout.lineRoles[lineIndex]
                let anchored = role == "kv-value" || role == "same-line-kv" || role == "top-center" || layout.scene == .document || layout.scene == .idCard
                let conf: Finding.Confidence
                if rule == .address {
                    conf = (text.count >= 4 && avgProb >= 0.68) ? .high : .medium
                } else if rule == .personName {
                    conf = (avgProb >= 0.78 && anchored) ? .high : .medium
                } else {
                    conf = (avgProb >= 0.75 && anchored) ? .high : .medium
                }
                results.append(AppleIntelligenceAdvisor.SemanticFinding(
                    lineIndex: lineIndex,
                    range: start..<end,
                    exactText: text,
                    rule: rule,
                    confidence: conf,
                    source: .coreML
                ))
            }
            currentRule = nil; currentStart = nil; currentEnd = nil; probSum = 0; tokenCount = 0
        }

        for idx in tagIDs.indices {
            guard idx < tokenRanges.count, let scalarRange = tokenRanges[idx] else {
                flushSpan()
                continue
            }
            let rawTag = labels[tagIDs[idx]] ?? "O"
            guard rawTag != "O", rawTag != "[PAD]",
                  let dash = rawTag.firstIndex(of: "-") else {
                flushSpan()
                continue
            }
            let prefix = String(rawTag[..<dash]).uppercased()
            let entityType = String(rawTag[rawTag.index(after: dash)...]).lowercased()
            guard let rule = mapEntityType(entityType) else {
                flushSpan()
                continue
            }
            let prob = idx < confidences.count ? confidences[idx] : 0.6

            if prefix == "S" {
                flushSpan()
                currentRule = rule
                currentStart = scalarRange.lowerBound
                currentEnd = scalarRange.upperBound
                probSum = prob
                tokenCount = 1
                flushSpan()
            } else if prefix == "B" {
                flushSpan()
                currentRule = rule
                currentStart = scalarRange.lowerBound
                currentEnd = scalarRange.upperBound
                probSum = prob
                tokenCount = 1
            } else if prefix == "I" || prefix == "E" {
                if currentRule == rule, let prevEnd = currentEnd, scalarRange.lowerBound <= prevEnd + 2 {
                    currentEnd = max(prevEnd, scalarRange.upperBound)
                    probSum += prob
                    tokenCount += 1
                    if prefix == "E" { flushSpan() }
                } else {
                    flushSpan()
                    currentRule = rule
                    currentStart = scalarRange.lowerBound
                    currentEnd = scalarRange.upperBound
                    probSum = prob
                    tokenCount = 1
                    if prefix == "E" { flushSpan() }
                }
            } else {
                flushSpan()
            }
        }
        flushSpan()
        return results
    }

    private static func mapEntityType(_ raw: String) -> TextRule? {
        switch raw {
        case "name", "per", "person": .personName
        case "address", "loc", "location": .address
        case "company", "organization", "org", "government": .organization
        default: nil
        }
    }

    // MARK: - Asset Loading

    private func loadAssets() -> (MLModel, WordPieceTokenizer, [Int: String])? {
        lock.lock()
        defer { lock.unlock() }
        if let model, let tokenizer, let labels {
            return (model, tokenizer, labels)
        }

        let modelURL = resolveModelURL()
        let vocabURL = modelDirectory.appending(path: "vocab.txt")
        let labelsURL = modelDirectory.appending(path: "labels.json")
        guard let modelURL,
              let vocabText = try? String(contentsOf: vocabURL, encoding: .utf8),
              let labelsData = try? Data(contentsOf: labelsURL),
              let rawLabels = try? JSONDecoder().decode([String: String].self, from: labelsData) else {
            return nil
        }

        let config = MLModelConfiguration()
        config.computeUnits = .all
        guard let loaded = try? MLModel(contentsOf: modelURL, configuration: config) else { return nil }

        var intLabels: [Int: String] = [:]
        for (k, v) in rawLabels {
            if let id = Int(k) { intLabels[id] = v }
        }
        let tok = WordPieceTokenizer(vocabText: vocabText)
        self.model = loaded
        self.tokenizer = tok
        self.labels = intLabels
        return (loaded, tok, intLabels)
    }

    private func resolveModelURL() -> URL? {
        for name in ["QuickCoverChineseNER.mlmodelc", "QuickCoverChineseNER.mlpackage"] {
            let candidate = modelDirectory.appending(path: name)
            if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
        }
        return nil
    }

    private func makeInt32Array(_ values: [Int32]) -> MLMultiArray? {
        guard let array = try? MLMultiArray(shape: [1, NSNumber(value: values.count)], dataType: .int32) else {
            return nil
        }
        let ptr = array.dataPointer.bindMemory(to: Int32.self, capacity: values.count)
        for i in values.indices { ptr[i] = values[i] }
        return array
    }
}
