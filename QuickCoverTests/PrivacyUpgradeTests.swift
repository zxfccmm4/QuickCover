import CoreGraphics
import Foundation
import ImageIO
import Testing
import UIKit

@testable import QuickCover

struct PrivacyUpgradeTests {

    private func quad(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> [CGPoint] {
        [CGPoint(x: x, y: y), CGPoint(x: x + w, y: y), CGPoint(x: x + w, y: y + h), CGPoint(x: x, y: y + h)]
    }

    // MARK: - TextRule Extensions & Validators

    @Test
    func extendedDeterministicRulesCatchSecretsLandlinesAndIntlPhones() {
        func rules(_ text: String) -> Set<TextRule> {
            Set(TextRuleMatcher.matches(in: text).map(\.rule))
        }

        #expect(rules("OPENAI_API_KEY=sk-proj-abcdef1234567890ABCD") == [.secret])
        #expect(rules("token: ghp_1234567890abcdefghij123456") == [.secret])
        #expect(rules("Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N_XgL0n3I9PlFUP0THsR8U") == [.secret])
        #expect(rules("postgres://admin:pass123@db.internal:5432/prod") == [.secret])
        #expect(rules("座机 021-68881234") == [.landline])
        #expect(rules("US Office +1 415-555-0199") == [.intlPhone])
        // Ensure existing exclusions stay untouched
        #expect(rules("400-800-1234") == [])
        #expect(rules("1,234,567,890") == [])
        #expect(rules("qc_support_2026") == [])
    }

    @Test
    func checksumValidatorsDistinguishValidIDAndLuhnFromOrderNumbers() {
        #expect(TextRuleValidator.isValidChineseID("11010519491231002X"))
        #expect(!TextRuleValidator.isValidChineseID("11010119900307777X"))
        #expect(!TextRuleValidator.passesLuhn("2026111500045678"))
        #expect(TextRuleValidator.passesLuhn("4111111111111111"))
    }

    // MARK: - 2D Layout Reconstruction

    @Test
    func layoutAnalyzerDetectsTwoCharNamesAcrossKVAndChatHeader() {
        let lines = [
            // Top-center chat header (2-char Chinese name)
            TextLine(quad: quad(490, 120, 190, 60), text: "李娜", lineHeight: 60),
            // Same-line KV
            TextLine(quad: quad(80, 400, 320, 48), text: "姓名：李明", lineHeight: 48),
            // Horizontal right-neighbor KV (label and value on separate OCR lines)
            TextLine(quad: quad(80, 500, 120, 48), text: "收货人", lineHeight: 48),
            TextLine(quad: quad(240, 500, 110, 48), text: "王强", lineHeight: 48),
            // Vertical below-neighbor KV + address continuation
            TextLine(quad: quad(80, 620, 140, 40), text: "收货地址", lineHeight: 40),
            TextLine(quad: quad(80, 675, 560, 48), text: "上海市浦东新区张江路 88 弄", lineHeight: 48),
            TextLine(quad: quad(80, 735, 220, 48), text: "3 号 502 室", lineHeight: 48),
            // Right-side chat message bubble to trigger chat scene classification
            TextLine(quad: quad(620, 900, 380, 52), text: "好的，明天 10:30 到", lineHeight: 52),
        ]

        let layout = LayoutAnalyzer.analyze(lines: lines, imageSize: CGSize(width: 1170, height: 2532))
        #expect(layout.scene == .chat)

        let hits = layout.kvHits
        #expect(hits.contains { $0.valueLineIndex == 0 && $0.exactText == "李娜" && $0.rule == .personName && $0.confidence == .high })
        #expect(hits.contains { $0.valueLineIndex == 1 && $0.exactText == "李明" && $0.rule == .personName && $0.valueRange != nil })
        #expect(hits.contains { $0.valueLineIndex == 3 && $0.exactText == "王强" && $0.rule == .personName && $0.confidence == .high })
        #expect(hits.contains { $0.valueLineIndex == 5 && $0.rule == .address && $0.confidence == .high })
        #expect(hits.contains { $0.valueLineIndex == 6 && $0.rule == .address && $0.confidence == .high })
    }

    // MARK: - Substring Quad Precision

    @Test
    func substringQuadMasksOnlySensitiveValueNotLabelPrefix() {
        let line = TextLine(quad: quad(100, 200, 600, 44), text: "地址：上海市徐汇区漕河泾路 88 号", lineHeight: 44)
        let range = SubstringQuadMapper.scalarRange(of: "上海市徐汇区漕河泾路 88 号", in: line.text)
        #expect(range != nil)
        if let range {
            let subQuad = SubstringQuadMapper.quad(for: range, in: line, rule: .address, allLines: [line])
            let subBox = Geometry.bounds(of: subQuad)
            let fullBox = Geometry.bounds(of: line.quad)
            // Substring box must start cleanly past the "地址：" label prefix and stay bounded by text padding.
            #expect(subBox.minX > fullBox.minX + 35)
            #expect(subBox.maxX <= fullBox.maxX + 20)
        }
    }

    @Test
    func substringQuadMapperHandlesSpacesAndSingleCharTypo() {
        let text = "收货人：张 三 丰"
        let collapsed = SubstringQuadMapper.scalarRange(of: "张三丰", in: text)
        #expect(collapsed != nil)

        let fuzzy = SubstringQuadMapper.scalarRange(of: "上海市张江路89号", in: "地址：上海市张江路88号")
        #expect(fuzzy != nil)
    }

    // MARK: - Custom Word Dictionary & Whitelist

    @Test
    @MainActor
    func customWordListAlwaysMasksAndWhitelistSuppresses() async throws {
        let defaults = try #require(UserDefaults(suiteName: "PrivacyUpgradeTests.dict"))
        defaults.removePersistentDomain(forName: "PrivacyUpgradeTests.dict")
        let store = CustomWordListStore(defaults: defaults)
        store.addAlwaysMask("秘密基地")
        store.addNeverMask("李明")

        let lines = [
            TextLine(quad: quad(20, 40, 400, 40), text: "今晚在秘密基地集合", lineHeight: 40),
            TextLine(quad: quad(20, 100, 300, 40), text: "姓名：李明", lineHeight: 40),
        ]
        let report = await AppleIntelligenceAdvisor.detectSensitiveEntities(
            lines: lines,
            existingFindings: [],
            imageSize: CGSize(width: 800, height: 400),
            customWords: store.snapshot(),
            allowAppleIntelligence: false
        )

        #expect(report.findings.contains { $0.exactText == "秘密基地" && $0.rule == .customWord && $0.confidence == .high })
        #expect(!report.findings.contains { $0.exactText == "李明" })
    }

    // MARK: - Medium-Confidence Candidate Flow (Dashed Outline -> Tap to Cover)

    @Test
    @MainActor
    func candidateItemsStartOffOnCanvasAndToggleToCovered() throws {
        let source = try PictureSource(data: Sample.jpeg(Sample.text("13812345678", at: CGPoint(x: 20, y: 20))))
        let defaults = try #require(UserDefaults(suiteName: "PrivacyUpgradeTests.candidates"))
        defaults.removePersistentDomain(forName: "PrivacyUpgradeTests.candidates")
        let model = EditorModel(picture: source, previewLongSide: 300, defaults: defaults)

        model.adopt(RecognitionResult(
            size: CGSize(width: 300, height: 150),
            findings: [
                Finding(kind: .text, rule: .personName, quad: quad(40, 50, 80, 20),
                        evidence: "小王", confidence: .medium, source: .nativeNLP),
            ],
            textLines: [
                TextLine(quad: quad(40, 50, 200, 20), text: "小王明天来取件", lineHeight: 20),
            ]
        ))

        #expect(model.uncoveredCandidates.count == 1)
        #expect(model.enabledItems.isEmpty)

        // Single tap on the candidate quad covers it
        let hit = try #require(model.hitItem(at: CGPoint(x: 120, y: 120), minimumSide: 44, smallTargetPad: 8))
        #expect(hit.origin == .candidate)
        model.toggle(hit.id)
        #expect(model.uncoveredCandidates.isEmpty)
        #expect(model.enabledItems.count == 1)

        model.undo()
        #expect(model.uncoveredCandidates.count == 1)
        model.coverAllCandidates()
        #expect(model.uncoveredCandidates.isEmpty)
        #expect(model.enabledItems.count == 1)
    }

    // MARK: - Long Screenshot Tiled OCR

    @Test
    func tiledRecognitionCapturesTopMiddleSeamAndBottomPhones() async throws {
        let size = CGSize(width: 800, height: 3200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let img = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 36, weight: .semibold),
                .foregroundColor: UIColor.black,
            ]
            ("Top 13800001111" as NSString).draw(at: CGPoint(x: 60, y: 180), withAttributes: attrs)
            ("Seam 13900002222" as NSString).draw(at: CGPoint(x: 60, y: 1620), withAttributes: attrs)
            ("Bottom 13700003333" as NSString).draw(at: CGPoint(x: 60, y: 2950), withAttributes: attrs)
        }.cgImage!

        let result = try await Recognizer(options: .init(enableLongImageTiling: true)).recognize(img)
        let phones = result.findings.filter { $0.rule == .phone }.map(\.evidence)
        #expect(phones.contains("13800001111"))
        #expect(phones.contains("13900002222"))
        #expect(phones.contains("13700003333"))
        #expect(phones.count == 3)
    }

    // MARK: - LocalModelManager, PP-OCR Decoders, Chinese NER & Bundled CoreML Verification

    @Test
    @MainActor
    func bundledCoreMLModelsAreCompiledAndReady() {
        let manager = LocalModelManager(bundle: .main)
        #expect(manager.visualSlotState == .bundledReady || manager.visualSlotState == .downloadedReady(bytes: 0))
        #expect(PaddleOCRCoreMLEngine.shared.isReady(bundle: .main))
        #expect(Bundle.main.url(forResource: "QuickCoverVisualPrivacy", withExtension: "mlmodelc") != nil)
        #expect(Bundle.main.url(forResource: "QuickCoverPPOCRDet", withExtension: "mlmodelc") != nil)
        #expect(Bundle.main.url(forResource: "QuickCoverPPOCRRec", withExtension: "mlmodelc") != nil)
        #expect(Bundle.main.url(forResource: "ppocr_keys_v1", withExtension: "txt") != nil)
    }

    @Test
    @MainActor
    func ocrEngineModeAndTogglesPersistCleanly() throws {
        let defaults = try #require(UserDefaults(suiteName: "PrivacyUpgradeTests.models"))
        defaults.removePersistentDomain(forName: "PrivacyUpgradeTests.models")
        let tempRoot = FileManager.default.temporaryDirectory.appending(path: "qc_test_models_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let manager = LocalModelManager(bundle: .main, storageRoot: tempRoot, defaults: defaults)
        #expect(manager.ocrEngineMode == .hybridSmart)
        manager.ocrEngineMode = .hybridAlways
        manager.isVisualCoreMLEnabled = false
        manager.isChineseNEREnabled = false

        let reloaded = LocalModelManager(bundle: .main, storageRoot: tempRoot, defaults: defaults)
        #expect(reloaded.ocrEngineMode == .hybridAlways)
        #expect(!reloaded.isVisualCoreMLEnabled)
        #expect(!reloaded.isChineseNEREnabled)
    }

    @Test
    func sha256AndPureSwiftZipExtractionWorkOffline() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appending(path: "qc_zip_test_\(UUID().uuidString)")
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        // Build a minimal valid STORED ZIP containing "hello.txt" -> "QuickCover"
        let fileName = Array("hello.txt".utf8)
        let payload = Array("QuickCover".utf8)
        let crc: UInt32 = 0x35B2B3F4 // standard CRC32 isn't validated by our header reader, payload exactness is
        var zip = Data()
        func append16(_ v: UInt16) { zip.append(UInt8(v & 0xFF)); zip.append(UInt8((v >> 8) & 0xFF)) }
        func append32(_ v: UInt32) {
            zip.append(UInt8(v & 0xFF)); zip.append(UInt8((v >> 8) & 0xFF))
            zip.append(UInt8((v >> 16) & 0xFF)); zip.append(UInt8((v >> 24) & 0xFF))
        }
        // Local file header
        append32(0x04034B50); append16(20); append16(0); append16(0); append16(0); append16(0)
        append32(crc); append32(UInt32(payload.count)); append32(UInt32(payload.count))
        append16(UInt16(fileName.count)); append16(0)
        zip.append(contentsOf: fileName)
        zip.append(contentsOf: payload)
        let cdStart = UInt32(zip.count)
        // Central directory header
        append32(0x02014B50); append16(20); append16(20); append16(0); append16(0); append16(0); append16(0)
        append32(crc); append32(UInt32(payload.count)); append32(UInt32(payload.count))
        append16(UInt16(fileName.count)); append16(0); append16(0); append16(0); append16(0); append32(0); append32(0)
        zip.append(contentsOf: fileName)
        let cdSize = UInt32(zip.count) - cdStart
        // End of central directory
        append32(0x06054B50); append16(0); append16(0); append16(1); append16(1)
        append32(cdSize); append32(cdStart); append16(0)

        let zipURL = tempDir.appending(path: "test.zip")
        try zip.write(to: zipURL)
        #expect(!LocalModelManager.verifySHA256(fileURL: zipURL, expectedHex: "0000"))
        #expect(LocalModelManager.isZipArchive(at: zipURL))

        // Regression check: URLSession downloads use `.tmp` filename without `.zip` suffix.
        let tmpDownloadURL = tempDir.appending(path: "CFNetworkDownload_12345.tmp")
        try zip.write(to: tmpDownloadURL)
        #expect(LocalModelManager.isZipArchive(at: tmpDownloadURL))

        let outDir = tempDir.appending(path: "out")
        try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
        try LocalModelManager.unzip(fileAt: tmpDownloadURL, to: outDir)
        let extracted = try String(contentsOf: outDir.appending(path: "hello.txt"), encoding: .utf8)
        #expect(extracted == "QuickCover")

        let nerRemote = try #require(LocalModelSlot.chinesePIINER.remotePack)
        #expect(nerRemote.fileName == "QuickCoverChineseNER-pack-v2.zip")
        #expect(nerRemote.expectedSHA256 == "50e316a6672a92605016028cff00c92012e6a1bce2d5853a657bf6762e562d60")
        #expect(nerRemote.url.absoluteString.hasSuffix("/QuickCoverChineseNER-pack-v2.zip"))
    }

    @Test
    @MainActor
    func realChineseNERPackImportsAndExtractsEntitiesEndToEnd() async throws {
        let fm = FileManager.default
        let pack = try #require(LocalModelSlot.chinesePIINER.remotePack)
        let repoOutput = URL(filePath: "/Users/steve/Downloads/QuickCover/tools/models/output")
        let v2Zip = repoOutput.appending(path: "QuickCoverChineseNER-pack-v2.zip")
        guard fm.fileExists(atPath: v2Zip.path) else {
            // Ignored output directory is unavailable in fresh CI checkouts.
            return
        }

        let suiteName = "QuickCover.RealNERImport.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let storageRoot = fm.temporaryDirectory.appending(path: "qc_real_ner_\(UUID().uuidString)", directoryHint: .isDirectory)
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            try? fm.removeItem(at: storageRoot)
        }

        // Simulate URLSession `.tmp` filename without `.zip` suffix.
        let tmpDownload = fm.temporaryDirectory.appending(path: "CFNetworkDownload_\(UUID().uuidString).tmp")
        try fm.copyItem(at: v2Zip, to: tmpDownload)
        defer { try? fm.removeItem(at: tmpDownload) }

        let manager = LocalModelManager(bundle: .main, storageRoot: storageRoot, defaults: defaults)
        try await manager.importOfflinePackage(from: tmpDownload, for: .chinesePIINER, expectedSHA256: pack.expectedSHA256)

        guard case .downloadedReady(let bytes) = manager.state(for: .chinesePIINER) else {
            Issue.record("Expected .downloadedReady after importing v2 ZIP, got \(manager.state(for: .chinesePIINER))")
            return
        }
        #expect(bytes > 40_000_000)

        let engine = try #require(manager.activeNERProviderSnapshot())
        let lineText = "收货人：李明 上海市浦东新区张江路88号"
        let line = TextLine(quad: quad(10, 10, 400, 40), text: lineText, lineHeight: 30)
        let layout = LayoutContext(scene: .document, kvHits: [], avatarFindings: [], lineRoles: [:])
        let results = await engine.detectEntities(in: [line], layout: layout)
        #expect(results.contains { $0.rule == .personName && $0.exactText.contains("李明") }, "Expected person name 李明 in \(results)")
        #expect(results.contains { $0.rule == .address && $0.exactText.contains("上海市") }, "Expected address 上海市 in \(results)")

        // Also verify legacy `.mlpackage` v1 archive unpacks & compiles cleanly if present.
        let v1Zip = repoOutput.appending(path: "QuickCoverChineseNER-pack.zip")
        if fm.fileExists(atPath: v1Zip.path) {
            let v1Root = fm.temporaryDirectory.appending(path: "qc_real_ner_v1_\(UUID().uuidString)", directoryHint: .isDirectory)
            defer { try? fm.removeItem(at: v1Root) }
            let v1Manager = LocalModelManager(bundle: .main, storageRoot: v1Root, defaults: defaults)
            try await v1Manager.importOfflinePackage(
                from: v1Zip,
                for: .chinesePIINER,
                expectedSHA256: "ef0b1d04c852f149085228902fd72f344c45c18993ad86e59bb5b36b935e1d8c"
            )
            if case .downloadedReady = v1Manager.state(for: .chinesePIINER) {
                // OK
            } else {
                Issue.record("Expected .downloadedReady for legacy mlpackage archive")
            }
        }
    }

    @Test
    func paddleOCRDBNetAndCTCDecodersProduceAccurateBoxesAndText() {
        // 1. DBNet connected component box extraction
        let w = 64, h = 64
        var map = [Float](repeating: 0.0, count: w * h)
        for y in 20..<28 {
            for x in 10..<40 {
                map[y * w + x] = 0.95
            }
        }
        let boxes = PaddleOCRCoreMLEngine.extractBoxes(
            fromProbMap: map,
            width: w,
            height: h,
            imageSize: CGSize(width: 640, height: 640),
            scale: 0.1,
            padOrigin: .zero
        )
        #expect(boxes.count == 1)
        if let box = boxes.first {
            #expect(box.minX < 110 && box.maxX > 390)
            #expect(box.minY < 210 && box.maxY > 270)
        }

        // 2. CTC greedy decode with blank=0 and repeated timesteps
        let dict = ["李", "明", "1", "3"]
        let numClasses = dict.count + 1
        // Timesteps: [blank, "李", "李", blank, "明", "1", "3"]
        let chosen = [0, 1, 1, 0, 2, 3, 4]
        var logits = [Float](repeating: -5.0, count: chosen.count * numClasses)
        for (t, cls) in chosen.enumerated() {
            logits[t * numClasses + cls] = 5.0
        }
        let decoded = PaddleOCRCoreMLEngine.ctcGreedyDecode(
            logits: logits,
            seqLen: chosen.count,
            numClasses: numClasses,
            dictionary: dict,
            quad: quad(0, 0, 200, 40),
            validRatio: 1.0
        )
        #expect(decoded.text == "李明13")
        #expect(decoded.confidence > 0.9)
        #expect(decoded.segments.count == 4)
        #expect(decoded.segments[0].start == 0 && decoded.segments[0].end == 1)
        #expect(decoded.segments[3].start == 3 && decoded.segments[3].end == 4)
    }

    @Test
    func wordPieceTokenizerAndCLUENERSpanDecoderAlignWithOriginalText() {
        let vocab = """
        [PAD]
        [UNK]
        [CLS]
        [SEP]
        收
        货
        人
        李
        明
        上
        海
        市
        ab
        ##cd
        """
        let tok = WordPieceTokenizer(vocabText: vocab)
        let lineText = "收货人李明 abcd 上海市"
        let encoded = tok.tokenize(lineText, maxLength: 16)
        #expect(encoded.inputIDs[0] == 2) // [CLS]
        #expect(encoded.inputIDs[4] == 7) // "李"
        #expect(encoded.inputIDs[5] == 8) // "明"
        #expect(encoded.inputIDs[6] == 12) // "ab"
        #expect(encoded.inputIDs[7] == 13) // "##cd"

        // Decode BIO CLUENER tags back to exact scalar ranges on `lineText`
        let labels: [Int: String] = [0: "O", 1: "B-name", 2: "I-name", 3: "B-address", 4: "I-address"]
        var tags = [Int](repeating: 0, count: 16)
        tags[4] = 1; tags[5] = 2 // "李明"
        tags[8] = 3; tags[9] = 4; tags[10] = 4 // "上海市"
        let confs = [Float](repeating: 0.92, count: 16)
        let layout = LayoutContext(scene: .document, kvHits: [], avatarFindings: [], lineRoles: [0: "kv-value"])

        let spans = CoreMLChinesePIINEREngine.decodeSpans(
            tagIDs: tags,
            confidences: confs,
            labels: labels,
            tokenRanges: encoded.scalarRanges,
            lineIndex: 0,
            lineText: lineText,
            layout: layout
        )
        #expect(spans.count == 2)
        #expect(spans[0].exactText == "李明" && spans[0].rule == .personName && spans[0].confidence == .high)
        #expect(spans[1].exactText == "上海市" && spans[1].rule == .address)
    }

    @Test
    func extendedChecklistCategoriesHaveValidSymbolsAndTranslations() {
        let languages = ["zh-Hans", "zh-Hant", "en"]
        let rules: [TextRule] = [.landline, .intlPhone, .passport, .secret, .creditCode, .personName, .address, .organization, .accountHandle, .financial, .otp, .customWord]
        let sampleQuad = quad(0, 0, 10, 10)

        for rule in rules {
            let item = MaskItem(id: 1, group: .text, origin: .suggestion, rule: rule, quad: sampleQuad, isOn: true, evidence: "test")
            #expect(UIImage(systemName: item.displaySystemImage) != nil, "Missing symbol for \(rule)")
            for lang in languages {
                let bundle = L10n.bundle(for: lang)
                let title = item.checklistTitle(number: nil, bundle: bundle)
                #expect(!title.isEmpty && !title.hasPrefix("row."), "Missing translation for \(rule) in \(lang)")
            }
        }
        let avatar = MaskItem(id: 99, group: .face, origin: .suggestion, rule: nil, quad: sampleQuad, isOn: true, evidence: "", isAvatar: true)
        #expect(UIImage(systemName: avatar.displaySystemImage) != nil)
        for lang in languages {
            let bundle = L10n.bundle(for: lang)
            let title = avatar.checklistTitle(number: nil, bundle: bundle)
            #expect(!title.isEmpty && !title.hasPrefix("row."), "Missing avatar translation in \(lang)")
            for key in [
                "engine.ocrSectionTitle",
                "engine.ocrMode.hybridSmart",
                "engine.importButton",
                "engine.ppocrSlotTitle",
                "settings.title",
                "settings.buttonLabel",
                "engine.heroSubtitle",
                "engine.offlineBadge",
                "engine.modelsSectionTitle",
                "engine.builtinSectionTitle",
                "privacy.dictionarySectionTitle",
                "engine.detail.specsHeader",
                "engine.nerAvailableSubtitle",
                "engine.statusDownloadable",
                "engine.statusDownloading",
                "engine.detail.downloadButton",
                "engine.detail.redownloadButton",
                "engine.detail.downloading",
                "engine.detail.verifyingAndCompiling",
                "engine.detail.cancelDownload",
                "engine.detail.importLocalFallback",
                "engine.detail.openReleasePage",
                "engine.detail.nerDownloadFooter",
                "engine.error.cancelled",
            ] {
                let val = L10n.text(key, bundle: bundle)
                #expect(!val.isEmpty && val != key, "Missing \(key) in \(lang)")
            }
        }
        let settingsSymbols = [
            "gearshape", "lock.shield.fill", "text.viewfinder", "car.fill",
            "cpu.fill", "rectangle.3.group.fill", "sparkles", "eye.slash.fill",
            "checkmark.shield.fill", "square.and.arrow.down", "trash",
            "arrow.down.circle.fill", "safari",
        ]
        for sym in settingsSymbols {
            #expect(UIImage(systemName: sym) != nil, "Missing settings symbol \(sym)")
        }
    }
}
