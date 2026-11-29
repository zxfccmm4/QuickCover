import Foundation
import NaturalLanguage

/// Zero-bundle-size on-device NLP privacy detector powered by `NSDataDetector` and `NaturalLanguage.NLTagger`.
/// Produces exact substring ranges on `TextLine`s with calibrated confidence (`high` vs `medium` candidate).
enum NativeNLPDetector {

    struct Hit: Equatable, Sendable {
        let lineIndex: Int
        let exactText: String
        let rule: TextRule
        let confidence: Finding.Confidence
    }

    private static let uiStopwords: Set<String> = [
        "微信", "支付宝", "淘宝", "京东", "拼多多", "美团", "顺丰", "圆通", "中通", "申通", "韵达",
        "今天", "昨天", "明天", "上午", "下午", "晚上", "星期", "确认", "取消", "提交", "返回",
        "详情", "全部", "照片", "截图", "订单", "快递", "首页", "我的", "设置", "登录", "注册",
        "已读", "未读", "发送", "复制", "删除", "保存", "导出", "分享", "欢迎光临",
        "wechat", "alipay", "confirm", "cancel", "submit", "back", "details", "settings", "login"
    ]

    static func detect(lines: [TextLine], layout: LayoutContext) -> [Hit] {
        var hits: [Hit] = []
        let addressDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.address.rawValue |
                                                 NSTextCheckingResult.CheckingType.phoneNumber.rawValue)

        for (index, line) in lines.enumerated() {
            let text = line.semanticText
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 2 else { continue }

            // 1. NSDataDetector for physical addresses & international/formatted phone numbers.
            if let addressDetector {
                let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
                for match in addressDetector.matches(in: trimmed, options: [], range: nsRange) {
                    guard let range = Range(match.range, in: trimmed) else { continue }
                    let sub = String(trimmed[range]).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard sub.count >= 5 else { continue }
                    switch match.resultType {
                    case .address:
                        hits.append(Hit(lineIndex: index, exactText: sub, rule: .address, confidence: .high))
                    case .phoneNumber:
                        let digitCount = sub.filter(\.isNumber).count
                        if digitCount >= 8 {
                            hits.append(Hit(lineIndex: index, exactText: sub, rule: .intlPhone, confidence: .high))
                        }
                    default:
                        break
                    }
                }
            }

            // 2. NaturalLanguage NLTagger for person names, organizations, and locations in full sentences.
            let tagger = NLTagger(tagSchemes: [.nameType])
            tagger.string = trimmed
            let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .joinNames]
            tagger.enumerateTags(in: trimmed.startIndex..<trimmed.endIndex, unit: .word, scheme: .nameType, options: options) { tag, tokenRange in
                guard let tag else { return true }
                let token = String(trimmed[tokenRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                guard token.count >= 2, token.count <= 32 else { return true }
                guard !uiStopwords.contains(token.lowercased()) else { return true }
                guard !token.allSatisfy(\.isNumber) else { return true }

                let role = layout.lineRoles[index]
                let isReinforced = role == "kv-value" || role == "same-line-kv" || role == "top-center" || layout.scene == .document || layout.scene == .idCard

                switch tag {
                case .personalName:
                    // Unlabeled person names go to dashed candidate review (.medium) unless strongly anchored,
                    // keeping zero false-positive blurring on ordinary prose.
                    let conf: Finding.Confidence = (isReinforced && layout.scene != .general) ? .high : .medium
                    hits.append(Hit(lineIndex: index, exactText: token, rule: .personName, confidence: conf))
                case .organizationName:
                    guard token.count >= 3 else { return true }
                    let conf: Finding.Confidence = (layout.scene == .document || role == "kv-value") ? .high : .medium
                    hits.append(Hit(lineIndex: index, exactText: token, rule: .organization, confidence: conf))
                case .placeName:
                    // Only flag longer place tokens (>= 4 chars) as medium candidate addresses to avoid city mentions in news.
                    guard token.count >= 4 else { return true }
                    hits.append(Hit(lineIndex: index, exactText: token, rule: .address, confidence: .medium))
                default:
                    break
                }
                return true
            }
        }
        return deduplicate(hits)
    }

    private static func deduplicate(_ hits: [Hit]) -> [Hit] {
        var out: [Hit] = []
        for h in hits {
            if let idx = out.firstIndex(where: { $0.lineIndex == h.lineIndex && ($0.exactText == h.exactText || $0.exactText.contains(h.exactText) || h.exactText.contains($0.exactText)) }) {
                if h.confidence == .high && out[idx].confidence == .medium {
                    out[idx] = h
                }
            } else {
                out.append(h)
            }
        }
        return out
    }
}
