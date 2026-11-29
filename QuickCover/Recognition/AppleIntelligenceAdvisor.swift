import CoreGraphics
import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// On-device semantic privacy detector combining:
/// 1. 2D Layout Key-Value pairing & chat headers/nicknames (`LayoutAnalyzer`, supports 2-char Chinese names)
/// 2. User local custom word list (`CustomWordListStore`)
/// 3. Expanded contextual rules (street addresses, passports, credit codes, OTPs, balances, order codes)
/// 4. Apple zero-size Native NLP (`NSDataDetector` + `NLTagger`)
/// 5. Optional CoreML Chinese PII NER (Milestone 2 on-demand offline slot)
/// 6. Windowed iOS 26/27 Apple Intelligence (`FoundationModels`) with spatial context & substring output
///
/// Runs 100% locally on-device with zero cloud network calls.
enum AppleIntelligenceAdvisor {

    enum Engine: Equatable, Sendable {
        case appleIntelligence
        case onDeviceContext
    }

    struct Advice: Equatable, Sendable {
        let sensitiveLineIndices: [Int]
        let engine: Engine
    }

    struct SemanticFinding: Equatable, Sendable {
        let lineIndex: Int
        let range: Range<Int>
        let exactText: String
        let rule: TextRule
        let confidence: Finding.Confidence
        let source: Finding.DetectionSource
    }

    struct ScanReport: Equatable, Sendable {
        let findings: [SemanticFinding]
        let avatarFindings: [Finding]
        let scene: DocumentScene
        let engine: Engine
    }

    /// True when the on-device Apple Intelligence `SystemLanguageModel` is available and ready.
    static var isAppleIntelligenceAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.availability == .available
        }
        #endif
        return false
    }

    /// Backward-compatible line-level API used by legacy callers/tests.
    static func detectSensitiveLines(_ lines: [String]) async -> Advice {
        guard !lines.isEmpty else {
            return Advice(sensitiveLineIndices: [], engine: isAppleIntelligenceAvailable ? .appleIntelligence : .onDeviceContext)
        }
        let textLines = lines.enumerated().map { idx, text in
            let y = CGFloat(idx) * 40
            let quad = [CGPoint(x: 0, y: y), CGPoint(x: 600, y: y), CGPoint(x: 600, y: y + 30), CGPoint(x: 0, y: y + 30)]
            return TextLine(quad: quad, text: text, lineHeight: 30)
        }
        let report = await detectSensitiveEntities(
            lines: textLines,
            existingFindings: [],
            imageSize: CGSize(width: 800, height: max(800, CGFloat(lines.count) * 45)),
            customWords: .empty,
            allowAppleIntelligence: true
        )
        let highIndices = Array(Set(report.findings.filter { $0.confidence == .high }.map(\.lineIndex))).sorted()
        return Advice(sensitiveLineIndices: highIndices, engine: report.engine)
    }

    /// Full precision substring-level semantic PII scanner across ALL OCR lines (no 40-line cap).
    static func detectSensitiveEntities(
        lines: [TextLine],
        existingFindings: [Finding],
        imageSize: CGSize,
        image: CGImage? = nil,
        customWords: CustomWordListStore.Snapshot = .empty,
        nerProvider: (any OnDevicePIINERProtocol)? = nil,
        allowAppleIntelligence: Bool = true
    ) async -> ScanReport {
        guard !lines.isEmpty else {
            return ScanReport(findings: [], avatarFindings: [], scene: .general,
                              engine: isAppleIntelligenceAvailable ? .appleIntelligence : .onDeviceContext)
        }

        let existingFaces = existingFindings.filter { $0.kind == .face }.map(\.box)
        let layout = LayoutAnalyzer.analyze(lines: lines, imageSize: imageSize, image: image, existingFaces: existingFaces)
        var collected: [SemanticFinding] = []

        func appendHit(lineIndex: Int, range: Range<Int>?, exactText: String, rule: TextRule,
                       confidence: Finding.Confidence, source: Finding.DetectionSource) {
            guard lines.indices.contains(lineIndex) else { return }
            let trimmed = exactText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !customWords.isWhitelisted(trimmed) else { return }
            let resolvedRange = range ?? SubstringQuadMapper.scalarRange(of: trimmed, in: lines[lineIndex].text)
            guard let resolvedRange, !resolvedRange.isEmpty else { return }
            collected.append(SemanticFinding(
                lineIndex: lineIndex,
                range: resolvedRange,
                exactText: trimmed,
                rule: rule,
                confidence: confidence,
                source: source
            ))
        }

        // 1. 2D Layout Key-Value pairs, chat header titles, and chat sender nickname candidates.
        for kv in layout.kvHits {
            appendHit(lineIndex: kv.valueLineIndex, range: kv.valueRange, exactText: kv.exactText,
                      rule: kv.rule, confidence: kv.confidence, source: .layoutKV)
        }

        // 2. Local custom always-mask dictionary (exact substring matches, highest trust).
        for word in customWords.alwaysMaskWords {
            let cleaned = word.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { continue }
            for (idx, line) in lines.enumerated() {
                if let r = SubstringQuadMapper.scalarRange(of: cleaned, in: line.text) {
                    appendHit(lineIndex: idx, range: r, exactText: cleaned, rule: .customWord,
                              confidence: .high, source: .customWord)
                }
            }
        }

        // 3. Expanded contextual rules (street addresses, passports, credit codes, order codes, OTPs, balances).
        for (idx, line) in lines.enumerated() {
            for hit in contextualHits(in: line.semanticText, lineIndex: idx) {
                appendHit(lineIndex: idx, range: nil, exactText: hit.exactText, rule: hit.rule,
                          confidence: hit.confidence, source: .layoutKV)
            }
        }

        // 4. Apple zero-size Native NLP (NSDataDetector + NLTagger).
        for nlpHit in NativeNLPDetector.detect(lines: lines, layout: layout) {
            appendHit(lineIndex: nlpHit.lineIndex, range: nil, exactText: nlpHit.exactText,
                      rule: nlpHit.rule, confidence: nlpHit.confidence, source: .nativeNLP)
        }

        // 5. Milestone 2 CoreML Chinese PII NER (when downloaded/provided).
        if let nerProvider {
            let nerHits = await nerProvider.detectEntities(in: lines, layout: layout)
            for hit in nerHits {
                appendHit(lineIndex: hit.lineIndex, range: hit.range, exactText: hit.exactText,
                          rule: hit.rule, confidence: hit.confidence, source: .coreML)
            }
        }

        // 6. Windowed Apple Intelligence FoundationModels (no 40-line cutoff, layout-annotated, substring output).
        var usedEngine: Engine = .onDeviceContext
        #if canImport(FoundationModels)
        if allowAppleIntelligence, #available(iOS 26.0, *), SystemLanguageModel.default.availability == .available {
            if let llmHits = await runWindowedFoundationModel(lines: lines, layout: layout, existingFindings: existingFindings) {
                usedEngine = .appleIntelligence
                for hit in llmHits {
                    appendHit(lineIndex: hit.lineIndex, range: nil, exactText: hit.exactText,
                              rule: hit.rule, confidence: hit.confidence, source: .appleIntelligence)
                }
            }
        }
        #endif

        let deduped = deduplicate(collected, lines: lines, existingFindings: existingFindings)
        return ScanReport(findings: deduped, avatarFindings: layout.avatarFindings, scene: layout.scene, engine: usedEngine)
    }

    // MARK: - Windowed FoundationModels

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    @Generable
    struct SensitiveEntity {
        @Guide(description: "0-based global line index from [index]")
        var lineIndex: Int
        @Guide(description: "Exact sensitive substring copied verbatim from that line, excluding labels like 姓名: or 地址:")
        var exactText: String
        @Guide(description: "Category: personName, address, organization, accountHandle, orderCode, financial, secret, plate, otp")
        var category: String
        @Guide(description: "Confidence: high or medium")
        var confidence: String
    }

    @available(iOS 26.0, *)
    @Generable
    struct SensitiveExtraction {
        var entities: [SensitiveEntity]
    }

    @available(iOS 26.0, *)
    private static func runWindowedFoundationModel(
        lines: [TextLine],
        layout: LayoutContext,
        existingFindings: [Finding]
    ) async -> [(lineIndex: Int, exactText: String, rule: TextRule, confidence: Finding.Confidence)]? {
        let instructions = """
        You are an on-device privacy assistant for an iOS screenshot redaction app (scene: \(layout.scene.rawValue)).
        Inspect numbered OCR lines with spatial hints and extract ONLY exact sensitive substrings:
        - personName: real person names, recipients, chat contacts, sender nicknames (exclude labels like 姓名: or 收货人:)
        - address: street/home/shipping addresses
        - organization: company, employer, hospital, school names
        - accountHandle: WeChat/QQ/social handles or account IDs
        - orderCode: order, tracking, invoice, or reference IDs
        - financial: bank balances, salaries, transfer/payment amounts
        - secret: passwords, API keys, tokens
        - otp: verification codes
        - plate: vehicle license plates
        Copy `exactText` verbatim from the line. Return `confidence` as "high" when certain, or "medium" when ambiguous.
        Ignore timestamps, generic buttons, UI navigation chrome, and boilerplate labels without values.
        """

        let windowSize = 28
        let overlap = 4
        let step = max(1, windowSize - overlap)
        var results: [(lineIndex: Int, exactText: String, rule: TextRule, confidence: Finding.Confidence)] = []
        var anySucceeded = false
        var start = 0
        // Cap windows at 8 (~200 lines) to guarantee responsive on-device execution.
        var windowsRun = 0

        while start < lines.count, windowsRun < 8 {
            let end = min(lines.count, start + windowSize)
            let promptLines = (start..<end).map { idx -> String in
                let role = layout.lineRoles[idx] ?? "text"
                let lineBox = Geometry.bounds(of: lines[idx].quad)
                let maskedTag = existingFindings.first { finding in
                    finding.kind == .text && overlapShare(lineBox, finding.box) >= 0.7
                }.map { " [ALREADY_MASKED:\($0.rule?.rawValue ?? "text")]" } ?? ""
                return "[\(idx)] (\(role))\(maskedTag) \(lines[idx].semanticText.prefix(140))"
            }.joined(separator: "\n")

            let session = LanguageModelSession(instructions: instructions)
            do {
                let response = try await session.respond(
                    to: "Extract sensitive substrings from these OCR lines:\n\(promptLines)",
                    generating: SensitiveExtraction.self
                )
                anySucceeded = true
                for entity in response.content.entities {
                    guard (start..<end).contains(entity.lineIndex) else { continue }
                    let cleaned = entity.exactText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard cleaned.count >= 2 else { continue }
                    let rule = mapCategory(entity.category)
                    let conf: Finding.Confidence = entity.confidence.lowercased() == "medium" ? .medium : .high
                    results.append((entity.lineIndex, cleaned, rule, conf))
                }
            } catch {
                // Continue remaining windows gracefully on single-window failure.
            }

            windowsRun += 1
            if end == lines.count { break }
            start += step
        }

        return anySucceeded ? results : nil
    }

    private static func mapCategory(_ raw: String) -> TextRule {
        switch raw.lowercased() {
        case "personname", "name", "person": .personName
        case "address", "location": .address
        case "organization", "company", "org": .organization
        case "accounthandle", "handle", "account", "username": .accountHandle
        case "ordercode", "order", "ref", "reference": .reference
        case "financial", "money", "balance", "amount": .financial
        case "secret", "password", "token", "key": .secret
        case "otp", "code": .otp
        case "plate", "licenseplate": .plate
        default: .personName
        }
    }
    #endif

    // MARK: - Expanded Contextual Rules

    private static let streetAddressPattern = try! NSRegularExpression(
        pattern: #"[\u4e00-\u9fff]{2,}(?:省|市|区|县)[\u4e00-\u9fff0-9A-Za-z\s\-]{2,}(?:路|街|道|巷|弄|号|栋|幢|室|楼|园|村)"#,
        options: []
    )
    private static let orderCodePattern = try! NSRegularExpression(
        pattern: #"\b[A-Z]{2,4}[-_]\d{4}[-_]\d{4,}\b"#,
        options: []
    )
    private static let cnPlatePattern = try! NSRegularExpression(
        pattern: #"[京津沪渝冀豫云辽黑湘皖鲁新苏浙赣鄂桂甘晋蒙陕吉闽贵粤青藏川宁琼][A-Z][·•\s]?[A-Z0-9]{5,6}"#,
        options: []
    )
    private static let passportPattern = try! NSRegularExpression(
        pattern: #"(?<![A-Z0-9])(?:[EG][0-9]{8}|E[A-Z][0-9]{7}|[CHM][0-9]{8})(?![A-Z0-9])"#,
        options: []
    )
    private static let creditCodePattern = try! NSRegularExpression(
        pattern: #"(?<![0-9A-Z])(?:91|92|93|11|12|51|52|53)[0-9]{6}[0-9A-HJ-NPQRTUWXY]{10}(?![0-9A-Z])"#,
        options: []
    )
    private static let otpContextPattern = try! NSRegularExpression(
        pattern: #"(?:验证码|校验码|动态码|verification\s*code|otp|passcode)[^0-9A-Za-z]{0,6}([0-9]{4,8})"#,
        options: [.caseInsensitive]
    )
    private static let financialContextPattern = try! NSRegularExpression(
        pattern: #"(?:余额|实付|工资|薪资|税后|总金额|转账金额|balance|salary)\s*[:：]?\s*([¥$€£]?\s*[0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?|[¥$€£]?\s*[0-9]+(?:\.[0-9]{1,2})?)\s*(?:元|RMB|USD|CNY)?"#,
        options: [.caseInsensitive]
    )
    private static let labeledValueFallbackPattern = try! NSRegularExpression(
        pattern: #"(?:姓名|收货人|收件人|联系人|寄件人|持卡人|户名|地址|住址|收货地址|详细地址|公司|单位|学校|微信号|微信|账号|账户|户号|订单号|单号|运单号|快递单号|流水号|车牌|密码|验证码|余额|实付|金额|工资|薪资|Name|Recipient|Contact|Address|Company|Account|Username|Order\s*(?:No|ID|#)|Tracking|License\s*Plate)\s*[:：#]?\s*(\S{2,})"#,
        options: [.caseInsensitive]
    )

    private static func contextualHits(in line: String, lineIndex: Int) -> [(exactText: String, rule: TextRule, confidence: Finding.Confidence)] {
        var hits: [(String, TextRule, Finding.Confidence)] = []
        let ns = line as NSString
        let fullRange = NSRange(location: 0, length: ns.length)

        func addMatches(_ regex: NSRegularExpression, group: Int = 0, rule: TextRule, conf: Finding.Confidence = .high) {
            for m in regex.matches(in: line, range: fullRange) where group < m.numberOfRanges {
                let r = m.range(at: group)
                guard r.location != NSNotFound, r.length > 0 else { continue }
                let text = ns.substring(with: r).trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { hits.append((text, rule, conf)) }
            }
        }

        addMatches(streetAddressPattern, rule: .address)
        addMatches(orderCodePattern, rule: .reference)
        addMatches(cnPlatePattern, rule: .plate)
        addMatches(creditCodePattern, rule: .creditCode)
        addMatches(otpContextPattern, group: 1, rule: .otp)
        addMatches(financialContextPattern, group: 1, rule: .financial)

        // Passport pattern requires contextual anchor on the line to avoid flagging generic product codes.
        let lower = line.lowercased()
        if lower.contains("护照") || lower.contains("通行证") || lower.contains("passport") || lower.contains("证件") {
            addMatches(passportPattern, rule: .passport)
        }

        // Fallback value extraction when a known label + value sit inside a longer sentence.
        addMatches(labeledValueFallbackPattern, group: 1, rule: .personName)
        return hits
    }

    /// Fast deterministic contextual privacy detector retained for unit checks & quick line filtering.
    static func contextualSensitiveIndices(in lines: [String]) -> [Int] {
        var matched: [Int] = []
        for (index, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 2 else { continue }
            if !contextualHits(in: trimmed, lineIndex: index).isEmpty {
                matched.append(index)
            }
        }
        return matched
    }

    // MARK: - Deduplication

    private static func deduplicate(_ items: [SemanticFinding], lines: [TextLine], existingFindings: [Finding]) -> [SemanticFinding] {
        var kept: [SemanticFinding] = []
        // Sort high confidence & more specific sources first so they win ties.
        let sorted = items.sorted { a, b in
            if a.confidence != b.confidence { return a.confidence == .high }
            if a.lineIndex != b.lineIndex { return a.lineIndex < b.lineIndex }
            let aSpan = a.range.upperBound - a.range.lowerBound
            let bSpan = b.range.upperBound - b.range.lowerBound
            return aSpan > bSpan
        }

        for candidate in sorted {
            // Skip spans that are already mostly masked by primary deterministic findings.
            let candidateQuad = SubstringQuadMapper.quad(for: candidate.range, in: lines[candidate.lineIndex], rule: candidate.rule, allLines: lines)
            let candidateBox = Geometry.bounds(of: candidateQuad)
            let alreadyMasked = existingFindings.contains { existing in
                existing.kind == .text && overlapShare(candidateBox, existing.box) >= 0.70
            }
            if alreadyMasked { continue }

            let dup = kept.contains { k in
                guard k.lineIndex == candidate.lineIndex else { return false }
                let overlapStart = max(k.range.lowerBound, candidate.range.lowerBound)
                let overlapEnd = min(k.range.upperBound, candidate.range.upperBound)
                guard overlapEnd > overlapStart else { return false }
                let inter = overlapEnd - overlapStart
                let minLen = max(min(k.range.upperBound - k.range.lowerBound, candidate.range.upperBound - candidate.range.lowerBound), 1)
                return Double(inter) / Double(minLen) >= 0.5
            }
            if !dup {
                kept.append(candidate)
            }
        }
        return kept
    }

    private static func overlapShare(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let inter = a.intersection(b)
        guard !inter.isNull else { return 0 }
        let area = inter.width * inter.height
        return area / max(min(a.width * a.height, b.width * b.height), 1)
    }
}
