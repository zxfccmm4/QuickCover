import CoreGraphics
import Foundation

/// High-level document/screenshot scene inferred from OCR geometry and anchor terms.
enum DocumentScene: String, Equatable, Sendable {
    case chat
    case idCard
    case document
    case developer
    case photo
    case general
}

/// Spatial Key-Value binding and layout-level privacy signals discovered before heavy NLP/LLM runs.
struct LayoutContext: Equatable, Sendable {
    struct KVHit: Equatable, Sendable {
        let labelLineIndex: Int?
        let valueLineIndex: Int
        /// Scalar range inside `TextLine.text` (NFKC) when the hit is a substring on the same line, or nil for whole line.
        let valueRange: Range<Int>?
        let exactText: String
        let rule: TextRule
        let confidence: Finding.Confidence
    }

    let scene: DocumentScene
    let kvHits: [KVHit]
    let avatarFindings: [Finding]
    let lineRoles: [Int: String]
}

/// Pure on-device 2D layout & geometry analyzer: classifies screenshot scenes, pairs separated
/// labels with values (including 2-character Chinese names), finds chat headers/sender nicknames,
/// and detects non-face chat avatars along left/right columns.
enum LayoutAnalyzer {
    typealias KVHit = LayoutContext.KVHit

    private struct LabelSpec {
        let keywords: [String]
        let rule: TextRule
        let allowTwoCharValue: Bool
    }

    private static let labelSpecs: [LabelSpec] = [
        LabelSpec(keywords: ["姓名", "真实姓名", "收货人", "收件人", "联系人", "寄件人", "持卡人", "户名", "开票人", "收款人", "复核", "申请人", "就诊人", "患者姓名", "联系人姓名", "name", "recipient", "contact", "cardholder"], rule: .personName, allowTwoCharValue: true),
        LabelSpec(keywords: ["收货地址", "详细地址", "家庭住址", "联系地址", "住址", "地址", "shipping address", "home address", "address"], rule: .address, allowTwoCharValue: false),
        LabelSpec(keywords: ["公司名称", "单位名称", "工作单位", "开户行", "购买方", "销售方", "学校", "公司", "单位", "company", "organization", "employer"], rule: .organization, allowTwoCharValue: false),
        LabelSpec(keywords: ["微信号", "微信", "账号", "账户", "用户名", "昵称", "qq号", "qq", "wechat", "username", "account", "handle"], rule: .accountHandle, allowTwoCharValue: true),
        LabelSpec(keywords: ["订单编号", "订单号", "运单号", "快递单号", "流水号", "单号", "商户单号", "交易单号", "order id", "order no", "tracking"], rule: .reference, allowTwoCharValue: false),
        LabelSpec(keywords: ["实付金额", "实付", "账户余额", "余额", "工资", "薪资", "税后", "总金额", "转账金额", "balance", "salary", "amount"], rule: .financial, allowTwoCharValue: false),
        LabelSpec(keywords: ["验证码", "校验码", "动态码", "verification code", "otp", "passcode"], rule: .otp, allowTwoCharValue: false),
        LabelSpec(keywords: ["车牌号", "车牌", "license plate"], rule: .plate, allowTwoCharValue: false),
        LabelSpec(keywords: ["密码", "口令", "password", "passwd"], rule: .secret, allowTwoCharValue: false),
    ]

    private static let genericChatChrome: Set<String> = [
        "微信", "wechat", "消息", "聊天", "聊天详情", "聊天信息", "返回", "发送", "语音", "按住说话",
        "文件传输助手", "群聊", "通讯录", "发现", "我", "取消", "搜索", "search", "cancel", "back",
        "details", "chat", "messages", "today", "yesterday", "今天", "昨天"
    ]

    static func analyze(lines: [TextLine], imageSize: CGSize, image: CGImage? = nil, existingFaces: [CGRect] = []) -> LayoutContext {
        guard !lines.isEmpty, imageSize.width > 0, imageSize.height > 0 else {
            return LayoutContext(scene: .general, kvHits: [], avatarFindings: [], lineRoles: [:])
        }

        let boxes = lines.map { Geometry.bounds(of: $0.rawQuad.count == 4 ? $0.rawQuad : $0.quad) }
        let scene = classifyScene(lines: lines, boxes: boxes, imageSize: imageSize, hasFace: !existingFaces.isEmpty)

        var lineRoles: [Int: String] = [:]
        var kvHits: [KVHit] = []
        var claimedValueLines: Set<Int> = []

        // 1. Same-line Key: Value extraction (captures only the value substring, supports 2-char names!).
        for (i, line) in lines.enumerated() {
            if let sameLine = matchSameLineKV(in: line.text) {
                kvHits.append(KVHit(labelLineIndex: i, valueLineIndex: i, valueRange: sameLine.range,
                                    exactText: sameLine.value, rule: sameLine.rule, confidence: .high))
                lineRoles[i] = "same-line-kv"
            }
        }

        // 2. Standalone Label -> Right-neighbor or Below-neighbor Value pairing.
        for (i, line) in lines.enumerated() {
            guard let spec = standaloneLabelSpec(for: line.text) else { continue }
            lineRoles[i] = "kv-label"
            let labelBox = boxes[i]
            let em = max(labelBox.height, 12)

            if let rightIdx = findRightValue(after: i, labelBox: labelBox, em: em, lines: lines, boxes: boxes, claimed: claimedValueLines),
               isPlausibleValue(lines[rightIdx].text, for: spec) {
                claimedValueLines.insert(rightIdx)
                lineRoles[rightIdx] = "kv-value"
                kvHits.append(KVHit(labelLineIndex: i, valueLineIndex: rightIdx, valueRange: nil,
                                    exactText: lines[rightIdx].text, rule: spec.rule, confidence: .high))
                if spec.rule == .address {
                    appendAddressContinuations(from: rightIdx, lines: lines, boxes: boxes, claimed: &claimedValueLines, kvHits: &kvHits, lineRoles: &lineRoles)
                }
            } else if let belowIdx = findBelowValue(under: i, labelBox: labelBox, em: em, lines: lines, boxes: boxes, claimed: claimedValueLines),
                      isPlausibleValue(lines[belowIdx].text, for: spec) {
                claimedValueLines.insert(belowIdx)
                lineRoles[belowIdx] = "kv-value"
                kvHits.append(KVHit(labelLineIndex: i, valueLineIndex: belowIdx, valueRange: nil,
                                    exactText: lines[belowIdx].text, rule: spec.rule, confidence: .high))
                if spec.rule == .address {
                    appendAddressContinuations(from: belowIdx, lines: lines, boxes: boxes, claimed: &claimedValueLines, kvHits: &kvHits, lineRoles: &lineRoles)
                }
            }
        }

        // 3. Chat-specific heuristics: top-center contact/group title & left-aligned sender nicknames.
        if scene == .chat {
            if let headerIdx = findChatHeaderTitle(lines: lines, boxes: boxes, imageSize: imageSize) {
                lineRoles[headerIdx] = "top-center"
                if !claimedValueLines.contains(headerIdx) {
                    claimedValueLines.insert(headerIdx)
                    kvHits.append(KVHit(labelLineIndex: nil, valueLineIndex: headerIdx, valueRange: nil,
                                        exactText: lines[headerIdx].text, rule: .personName, confidence: .high))
                }
            }
            for senderIdx in findChatSenderNicknames(lines: lines, boxes: boxes, imageSize: imageSize, excluding: claimedValueLines) {
                lineRoles[senderIdx] = "chat-sender"
                kvHits.append(KVHit(labelLineIndex: nil, valueLineIndex: senderIdx, valueRange: nil,
                                    exactText: lines[senderIdx].text, rule: .personName, confidence: .medium))
            }
        }

        // Tag remaining spatial positions so LLM prompts get structural context.
        for (i, box) in boxes.enumerated() where lineRoles[i] == nil {
            if box.midX < imageSize.width * 0.45 {
                lineRoles[i] = "left"
            } else if box.midX > imageSize.width * 0.55 {
                lineRoles[i] = "right"
            } else {
                lineRoles[i] = "center"
            }
        }

        // 4. Zero-model geometric chat avatar detection when image pixels are available.
        let avatarFindings: [Finding]
        if scene == .chat, let image {
            avatarFindings = ChatAvatarDetector.detect(in: image, imageSize: imageSize, textBoxes: boxes, existingFaces: existingFaces)
        } else {
            avatarFindings = []
        }

        return LayoutContext(scene: scene, kvHits: kvHits, avatarFindings: avatarFindings, lineRoles: lineRoles)
    }

    // MARK: - Scene Classification

    private static func classifyScene(lines: [TextLine], boxes: [CGRect], imageSize: CGSize, hasFace: Bool) -> DocumentScene {
        let joined = lines.map(\.text).joined(separator: "\n").lowercased()
        let aspect = imageSize.height / max(imageSize.width, 1)

        let idTerms = ["公民身份号码", "居民身份证", "签发机关", "有效期限", "出生日期"]
        if idTerms.contains(where: { joined.contains($0) }) || (hasFace && aspect < 1.2 && lines.count <= 14 && joined.contains("住址")) {
            return .idCard
        }

        let devTerms = ["bearer ", "api_key", "apikey", "secret", "postgres://", "redis://", "localhost", "192.168.", "10.0.", "token=", "authorization"]
        if devTerms.filter({ joined.contains($0) }).count >= 2 || (joined.contains("{") && joined.contains("}") && joined.contains("key")) {
            return .developer
        }

        let docTerms = ["购买方", "销售方", "纳税人识别号", "开票人", "收款人", "运单号", "快递单号", "订单编号", "收货地址", "invoice", "tracking", "subtotal"]
        if docTerms.filter({ joined.contains($0) }).count >= 2 {
            return .document
        }

        // Chat heuristic: portrait screen + top header candidate or staggered left/right bubbles + timestamps.
        if aspect >= 1.4 {
            let hasHeader = findChatHeaderTitle(lines: lines, boxes: boxes, imageSize: imageSize) != nil
            let hasLeft = boxes.contains { $0.minX >= imageSize.width * 0.10 && $0.maxX <= imageSize.width * 0.78 && $0.minY > imageSize.height * 0.12 }
            let hasRight = boxes.contains { $0.maxX >= imageSize.width * 0.75 && $0.minX >= imageSize.width * 0.25 && $0.minY > imageSize.height * 0.12 }
            let hasTimestamp = lines.contains { isTimeLike($0.text) }
            if (hasHeader && (hasLeft || hasRight)) || (hasLeft && hasRight && hasTimestamp) {
                return .chat
            }
        }

        let totalArea = imageSize.width * imageSize.height
        let textArea = boxes.reduce(CGFloat(0)) { $0 + $1.width * $1.height }
        if lines.count <= 4 && (textArea / max(totalArea, 1)) < 0.05 {
            return .photo
        }
        return .general
    }

    // MARK: - Key-Value Helpers

    private static func matchSameLineKV(in line: String) -> (rule: TextRule, value: String, range: Range<Int>)? {
        let normalized = line.precomposedStringWithCompatibilityMapping
        let scalars = Array(normalized.unicodeScalars)
        guard !scalars.isEmpty else { return nil }

        // Look for explicit colon or whitespace separator after a known label keyword.
        for spec in labelSpecs {
            for kw in spec.keywords {
                let pattern = "(?i)(?:^|[\\s，,;；|])(\(NSRegularExpression.escapedPattern(for: kw)))\\s*[:：#]?\\s*([^\\s,，;；|][^,，;；|]*)$"
                guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
                let ns = normalized as NSString
                guard let m = regex.firstMatch(in: normalized, range: NSRange(location: 0, length: ns.length)),
                      m.numberOfRanges >= 3 else { continue }
                let valNSRange = m.range(at: 2)
                guard valNSRange.location != NSNotFound, valNSRange.length > 0,
                      let swiftRange = Range(valNSRange, in: normalized) else { continue }
                let value = String(normalized[swiftRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                guard isPlausibleValue(value, for: spec) else { continue }
                let start = normalized.unicodeScalars.distance(from: normalized.startIndex, to: swiftRange.lowerBound)
                let end = normalized.unicodeScalars.distance(from: normalized.startIndex, to: swiftRange.upperBound)
                guard end > start else { continue }
                return (spec.rule, value, start..<end)
            }
        }
        return nil
    }

    private static func standaloneLabelSpec(for raw: String) -> LabelSpec? {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = cleaned.last, last == ":" || last == "：" || last == "#" {
            cleaned.removeLast()
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty, cleaned.count <= 16 else { return nil }
        for spec in labelSpecs {
            if spec.keywords.contains(where: { $0.lowercased() == cleaned }) {
                return spec
            }
        }
        return nil
    }

    private static func isPlausibleValue(_ raw: String, for spec: LabelSpec) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if standaloneLabelSpec(for: trimmed) != nil { return false }
        if isTimeLike(trimmed) { return false }
        let minLen = spec.allowTwoCharValue ? 2 : 3
        guard trimmed.count >= minLen else { return false }
        if spec.rule == .personName {
            guard trimmed.count <= 24, !genericChatChrome.contains(trimmed.lowercased()) else { return false }
        }
        return true
    }

    private static func findRightValue(after labelIdx: Int, labelBox: CGRect, em: CGFloat,
                                       lines: [TextLine], boxes: [CGRect], claimed: Set<Int>) -> Int? {
        var best: (idx: Int, dx: CGFloat)?
        for j in lines.indices where j != labelIdx && !claimed.contains(j) {
            let b = boxes[j]
            let sharedY = min(labelBox.maxY, b.maxY) - max(labelBox.minY, b.minY)
            guard sharedY >= 0.45 * min(labelBox.height, b.height) else { continue }
            let dx = b.minX - labelBox.maxX
            guard dx >= -0.5 * em, dx <= 10.0 * em else { continue }
            if best.map({ dx < $0.dx }) ?? true { best = (j, dx) }
        }
        return best?.idx
    }

    private static func findBelowValue(under labelIdx: Int, labelBox: CGRect, em: CGFloat,
                                       lines: [TextLine], boxes: [CGRect], claimed: Set<Int>) -> Int? {
        var best: (idx: Int, dy: CGFloat)?
        for j in lines.indices where j != labelIdx && !claimed.contains(j) {
            let b = boxes[j]
            let dy = b.minY - labelBox.maxY
            guard dy >= -0.25 * em, dy <= 2.2 * em else { continue }
            let alignedLeft = abs(b.minX - labelBox.minX) <= 3.0 * em
            let overlapsX = min(b.maxX, labelBox.maxX) - max(b.minX, labelBox.minX) > 0
            guard alignedLeft || overlapsX else { continue }
            if best.map({ dy < $0.dy }) ?? true { best = (j, dy) }
        }
        return best?.idx
    }

    private static func appendAddressContinuations(from startIdx: Int, lines: [TextLine], boxes: [CGRect],
                                                   claimed: inout Set<Int>, kvHits: inout [KVHit], lineRoles: inout [Int: String]) {
        var current = startIdx
        for _ in 0..<2 {
            let curBox = boxes[current]
            let em = max(curBox.height, 12)
            let next = lines.indices.first { j in
                j != current && !claimed.contains(j) &&
                boxes[j].minY - curBox.maxY >= -0.2 * em &&
                boxes[j].minY - curBox.maxY <= 1.2 * em &&
                abs(boxes[j].minX - curBox.minX) <= 2.2 * em &&
                standaloneLabelSpec(for: lines[j].text) == nil &&
                looksLikeAddressContinuation(lines[j].text)
            }
            guard let next else { break }
            claimed.insert(next)
            lineRoles[next] = "kv-value"
            kvHits.append(KVHit(labelLineIndex: nil, valueLineIndex: next, valueRange: nil,
                                exactText: lines[next].text, rule: .address, confidence: .high))
            current = next
        }
    }

    private static func looksLikeAddressContinuation(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return false }
        let markers = ["路", "街", "道", "巷", "弄", "号", "栋", "幢", "室", "楼", "区", "县", "村", "镇", "园", "Building", "Floor", "Suite", "Rd", "St", "Ave"]
        return markers.contains { trimmed.localizedCaseInsensitiveContains($0) }
    }

    // MARK: - Chat Heuristics

    private static func findChatHeaderTitle(lines: [TextLine], boxes: [CGRect], imageSize: CGSize) -> Int? {
        let topLimit = imageSize.height * 0.13
        let minTop = imageSize.height * 0.025
        let centerX = imageSize.width * 0.5
        var best: (idx: Int, dist: CGFloat)?
        for (i, box) in boxes.enumerated() {
            guard box.midY >= minTop, box.midY <= topLimit else { continue }
            guard box.width <= imageSize.width * 0.55 else { continue }
            let dist = abs(box.midX - centerX)
            guard dist <= imageSize.width * 0.12 else { continue }
            let text = lines[i].text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (1...18).contains(text.count) else { continue }
            if isTimeLike(text) || genericChatChrome.contains(text.lowercased()) { continue }
            // Strip group member count suffix e.g. "产品研发群 (12)"
            if best.map({ dist < $0.dist }) ?? true { best = (i, dist) }
        }
        return best?.idx
    }

    private static func findChatSenderNicknames(lines: [TextLine], boxes: [CGRect], imageSize: CGSize, excluding: Set<Int>) -> [Int] {
        var result: [Int] = []
        for (i, box) in boxes.enumerated() where !excluding.contains(i) {
            let trimmed = lines[i].text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (2...14).contains(trimmed.count) else { continue }
            guard !isTimeLike(trimmed), !genericChatChrome.contains(trimmed.lowercased()) else { continue }
            guard standaloneLabelSpec(for: trimmed) == nil else { continue }
            // Group sender nicknames typically sit in left column above a wider/taller message bubble line.
            guard box.minY > imageSize.height * 0.12,
                  box.minX >= imageSize.width * 0.10, box.minX <= imageSize.width * 0.25,
                  box.width <= imageSize.width * 0.35 else { continue }
            let hasBubbleBelow = boxes.indices.contains { j in
                j != i &&
                boxes[j].minY > box.maxY && boxes[j].minY - box.maxY <= box.height * 1.8 &&
                abs(boxes[j].minX - box.minX) <= box.height * 2.5
            }
            if hasBubbleBelow {
                result.append(i)
            }
        }
        return result
    }

    private static func isTimeLike(_ raw: String) -> Bool {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.range(of: #"^(?:[01]?\d|2[0-3]):[0-5]\d$"#, options: .regularExpression) != nil { return true }
        if t.range(of: #"^(?:昨天|今天|上午|下午|晚上|星期[一二三四五六日天])\s*(?:[01]?\d|2[0-3]):[0-5]\d$"#, options: .regularExpression) != nil { return true }
        return false
    }
}

/// Zero-model geometric detector for non-face chat avatars along fixed left/right columns.
enum ChatAvatarDetector {

    static func detect(in image: CGImage, imageSize: CGSize, textBoxes: [CGRect], existingFaces: [CGRect]) -> [Finding] {
        let w = imageSize.width, h = imageSize.height
        guard w >= 200, h >= 300 else { return [] }
        let sampleSize = CGSize(width: 240, height: max(240, Int((240.0 * h / w).rounded())))
        guard let small = image.resized(to: sampleSize),
              let ctx = CGImage.rgbaContext(width: small.width, height: small.height) else { return [] }
        ctx.draw(small, in: CGRect(x: 0, y: 0, width: small.width, height: small.height))
        guard let ptr = ctx.data else { return [] }

        let sw = small.width, sh = small.height
        let rowBytes = ctx.bytesPerRow
        let bytes = ptr.bindMemory(to: UInt8.self, capacity: rowBytes * sh)

        func luma(_ x: Int, _ y: Int) -> Int {
            let cx = min(max(x, 0), sw - 1), cy = min(max(y, 0), sh - 1)
            let i = cy * rowBytes + cx * 4
            return (Int(bytes[i]) * 299 + Int(bytes[i + 1]) * 587 + Int(bytes[i + 2]) * 114) / 1000
        }

        // Estimate dominant chat canvas background luma from center column strips.
        var hist = [Int](repeating: 0, count: 256)
        for y in stride(from: Int(Double(sh) * 0.14), to: Int(Double(sh) * 0.88), by: 3) {
            hist[luma(sw / 2, y)] += 1
        }
        let bgLuma = hist.enumerated().max(by: { $0.element < $1.element })?.offset ?? 245

        let avatarSidePx = w * 0.105
        let scaleX = CGFloat(sw) / w
        let scaleY = CGFloat(sh) / h
        let minTopY = h * 0.12
        let maxBottomY = h * 0.90

        // Use text lines inside chat region as vertical anchors for left/right avatar slots.
        var candidateBoxes: [CGRect] = []
        for tBox in textBoxes where tBox.minY >= minTopY && tBox.maxY <= maxBottomY {
            // Left-side incoming message avatar or right-side outgoing message avatar.
            let isLeftMessage = tBox.minX >= w * 0.13 && tBox.minX <= w * 0.28
            let isRightMessage = tBox.maxX >= w * 0.72 && tBox.maxX <= w * 0.87
            guard isLeftMessage || isRightMessage else { continue }

            let patchX = isLeftMessage ? max(w * 0.025, tBox.minX - avatarSidePx * 1.28) : min(w * 0.975 - avatarSidePx, tBox.maxX + avatarSidePx * 0.28)
            let patchRect = CGRect(x: patchX, y: max(minTopY, tBox.minY - avatarSidePx * 0.12), width: avatarSidePx, height: avatarSidePx)

            // Skip if overlaps existing face or text box or an already recorded avatar candidate.
            if existingFaces.contains(where: { overlapShare($0, patchRect) > 0.25 }) { continue }
            if textBoxes.contains(where: { overlapShare($0, patchRect) > 0.25 }) { continue }
            if candidateBoxes.contains(where: { overlapShare($0, patchRect) > 0.25 }) { continue }

            // Measure pixel contrast/texture variance inside the candidate square in downscaled bitmap.
            let sx0 = max(0, Int(patchRect.minX * scaleX))
            let sy0 = max(0, Int(patchRect.minY * scaleY))
            let sx1 = min(sw - 1, Int(patchRect.maxX * scaleX))
            let sy1 = min(sh - 1, Int(patchRect.maxY * scaleY))
            guard sx1 - sx0 >= 8, sy1 - sy0 >= 8 else { continue }

            var diffCount = 0
            var totalCount = 0
            var minL = 255, maxL = 0
            for y in sy0...sy1 {
                for x in sx0...sx1 {
                    let l = luma(x, y)
                    minL = min(minL, l)
                    maxL = max(maxL, l)
                    if abs(l - bgLuma) >= 18 { diffCount += 1 }
                    totalCount += 1
                }
            }
            let coverage = Double(diffCount) / Double(max(totalCount, 1))
            let contrast = maxL - minL
            if coverage >= 0.35 && contrast >= 28 {
                candidateBoxes.append(patchRect)
            }
        }

        // Only emit high-confidence avatars when vertically aligned in realistic chat columns (or ≥2 aligned).
        return candidateBoxes.map { rect in
            let quad = [
                CGPoint(x: rect.minX, y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.maxY),
                CGPoint(x: rect.minX, y: rect.maxY),
            ]
            return Finding(kind: .avatar, rule: nil, quad: quad, evidence: "",
                           confidence: candidateBoxes.count >= 2 ? .high : .medium,
                           source: .layoutKV)
        }
    }

    private static func overlapShare(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let inter = a.intersection(b)
        guard !inter.isNull else { return 0 }
        let area = inter.width * inter.height
        return area / max(min(a.width * a.height, b.width * b.height), 1)
    }
}
