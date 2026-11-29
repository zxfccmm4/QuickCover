import Compression
import CoreGraphics
import CoreML
import CryptoKit
import Foundation
import Observation
import Vision

/// User-selectable on-device OCR execution strategy in Settings.
enum OCREngineMode: String, CaseIterable, Identifiable, Sendable, Codable {
    /// Apple Vision only (0 ms extra latency).
    case visionOnly
    /// Apple Vision primary + automatic PP-OCR Mobile fallback on low-confidence, compressed, or dense screenshots.
    case hybridSmart
    /// Always run both Apple Vision and on-device PP-OCR Mobile, merging bounding boxes for maximum recall.
    case hybridAlways

    var id: String { rawValue }
}

/// Remote downloadable archive metadata for optional on-demand model packs.
struct RemoteModelPack: Equatable, Sendable {
    let url: URL
    let releasePageURL: URL
    let fileName: String
    let expectedSHA256: String
    let sizeMB: Double
}

/// Real-time state for an explicit user-triggered model download.
enum ModelDownloadPhase: Equatable, Sendable {
    case idle
    case downloading(progress: Double, receivedBytes: Int64, totalBytes: Int64)
    case verifyingAndCompiling
}

/// Offline CoreML model slots managed locally with zero background network activity.
enum LocalModelSlot: String, CaseIterable, Identifiable, Sendable {
    case paddleOCR
    case visualPrivacyDetector
    case chinesePIINER

    var id: String { rawValue }

    var fileName: String {
        switch self {
        case .paddleOCR: "QuickCoverPPOCRDet.mlmodelc"
        case .visualPrivacyDetector: "QuickCoverVisualPrivacy.mlmodelc"
        case .chinesePIINER: "QuickCoverChineseNER.mlmodelc"
        }
    }

    var packageName: String {
        switch self {
        case .paddleOCR: "QuickCoverPPOCRDet.mlpackage"
        case .visualPrivacyDetector: "QuickCoverVisualPrivacy.mlpackage"
        case .chinesePIINER: "QuickCoverChineseNER.mlpackage"
        }
    }

    var estimatedSizeMB: Int {
        switch self {
        case .paddleOCR: 8
        case .visualPrivacyDetector: 6
        case .chinesePIINER: 45
        }
    }

    /// Optional hosted pack for models kept outside the main app bundle to keep install size minimal.
    var remotePack: RemoteModelPack? {
        switch self {
        case .paddleOCR, .visualPrivacyDetector:
            nil
        case .chinesePIINER:
            RemoteModelPack(
                url: URL(string: "https://github.com/zxfccmm4/QuickCover/releases/download/v1.2-8/QuickCoverChineseNER-pack-v2.zip")!,
                releasePageURL: URL(string: "https://github.com/zxfccmm4/QuickCover/releases/tag/v1.2-8")!,
                fileName: "QuickCoverChineseNER-pack-v2.zip",
                expectedSHA256: "50e316a6672a92605016028cff00c92012e6a1bce2d5853a657bf6762e562d60",
                sizeMB: 44.7
            )
        }
    }
}

/// Availability & runtime status of a local offline model slot.
enum LocalModelState: Equatable, Sendable {
    case bundledReady
    case downloadedReady(bytes: Int64)
    case heuristicFallback
    case notDownloaded
}

enum LocalModelImportError: LocalizedError, Equatable {
    case accessDenied
    case sha256Mismatch
    case invalidPackageStructure(detail: String? = nil)
    case zipExtractionFailed
    case downloadUnavailable
    case httpError(statusCode: Int)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .accessDenied: L10n.text("engine.error.accessDenied")
        case .sha256Mismatch: L10n.text("engine.error.sha256Mismatch")
        case .invalidPackageStructure(let detail):
            if let detail, !detail.isEmpty {
                "\(L10n.text("engine.error.invalidStructure")) (\(detail))"
            } else {
                L10n.text("engine.error.invalidStructure")
            }
        case .zipExtractionFailed: L10n.text("engine.error.zipFailed")
        case .downloadUnavailable: L10n.text("engine.error.downloadUnavailable")
        case .httpError(let statusCode): String(format: L10n.text("engine.error.httpStatus"), statusCode)
        case .cancelled: L10n.text("engine.error.cancelled")
        }
    }
}

/// Pluggable protocol for on-device visual privacy detectors (license plates, chat avatars, stamps).
protocol VisualPrivacyDetectorProtocol: Sendable {
    func detect(in image: CGImage, layout: LayoutContext, existingFaces: [CGRect]) async -> [Finding]
}

/// Pluggable protocol for on-device CoreML PII NER models (e.g. quantized Chinese MacBERT/RoBERTa or GLiNER).
protocol OnDevicePIINERProtocol: Sendable {
    func detectEntities(in lines: [TextLine], layout: LayoutContext) async -> [AppleIntelligenceAdvisor.SemanticFinding]
}

/// Default heuristic visual detector: leverages `ChatAvatarDetector` from `LayoutAnalyzer`.
struct HeuristicVisualPrivacyDetector: VisualPrivacyDetectorProtocol {
    func detect(in image: CGImage, layout: LayoutContext, existingFaces: [CGRect]) async -> [Finding] {
        layout.avatarFindings
    }
}

/// CoreML-backed visual detector (~5.9 MB YOLOv8n license plate detector + geometric chat avatar fallback).
final class CoreMLVisualPrivacyDetector: VisualPrivacyDetectorProtocol, @unchecked Sendable {
    private let modelURL: URL
    private var cachedModel: VNCoreMLModel?
    private let lock = NSLock()

    init(modelURL: URL) {
        self.modelURL = modelURL
    }

    func releaseCachedModel() {
        lock.lock()
        cachedModel = nil
        lock.unlock()
    }

    private func loadModel() -> VNCoreMLModel? {
        lock.lock()
        defer { lock.unlock() }
        if let cachedModel { return cachedModel }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        guard let mlModel = try? MLModel(contentsOf: modelURL, configuration: config),
              let vnModel = try? VNCoreMLModel(for: mlModel) else { return nil }
        cachedModel = vnModel
        return vnModel
    }

    func detect(in image: CGImage, layout: LayoutContext, existingFaces: [CGRect]) async -> [Finding] {
        var results = layout.avatarFindings
        guard let vnModel = loadModel() else { return results }
        let size = CGSize(width: image.width, height: image.height)
        let request = VNCoreMLRequest(model: vnModel)
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up)
        guard (try? handler.perform([request])) != nil,
              let observations = request.results as? [VNRecognizedObjectObservation] else {
            return results
        }
        for obs in observations {
            guard let top = obs.labels.first, top.confidence >= 0.45 else { continue }
            let rect = VNImageRectForNormalizedRect(obs.boundingBox, Int(size.width), Int(size.height))
            let upright = CGRect(x: rect.minX, y: size.height - rect.maxY, width: rect.width, height: rect.height)
            let quad = [
                CGPoint(x: upright.minX, y: upright.minY),
                CGPoint(x: upright.maxX, y: upright.minY),
                CGPoint(x: upright.maxX, y: upright.maxY),
                CGPoint(x: upright.minX, y: upright.maxY),
            ]
            let label = top.identifier.lowercased()
            let conf: Finding.Confidence = top.confidence >= 0.65 ? .high : .medium
            if label.contains("avatar") {
                if !existingFaces.contains(where: { $0.intersects(upright) }) {
                    results.append(Finding(kind: .avatar, rule: nil, quad: quad, evidence: "", confidence: conf, source: .coreML))
                }
            } else {
                // License plate detector output (e.g. "license_plate" / "plate" / single-class label "0")
                results.append(Finding(kind: .text, rule: .plate, quad: quad, evidence: "", confidence: conf, source: .coreML))
            }
        }
        return results
    }
}

/// Manages local offline model slots, OCR engine mode, local ZIP/.mlpackage import, SHA-256 verification,
/// and memory cache cleanup. Zero automatic network calls ever occur.
@MainActor
@Observable
final class LocalModelManager {

    static let shared = LocalModelManager()

    private let bundle: Bundle
    private let defaults: UserDefaults
    let storageRoot: URL

    private nonisolated static let ocrModeKey = "models.ocrEngineMode"
    private nonisolated static let visualEnabledKey = "models.visualCoreMLEnabled"
    private nonisolated static let nerEnabledKey = "models.chineseNEREnabled"

    var ocrEngineMode: OCREngineMode {
        didSet { defaults.set(ocrEngineMode.rawValue, forKey: Self.ocrModeKey) }
    }
    var isVisualCoreMLEnabled: Bool {
        didSet { defaults.set(isVisualCoreMLEnabled, forKey: Self.visualEnabledKey) }
    }
    var isChineseNEREnabled: Bool {
        didSet { defaults.set(isChineseNEREnabled, forKey: Self.nerEnabledKey) }
    }

    private(set) var paddleOCRSlotState: LocalModelState = .notDownloaded
    private(set) var visualSlotState: LocalModelState = .heuristicFallback
    private(set) var nerSlotState: LocalModelState = .notDownloaded
    private(set) var isImporting = false
    private(set) var activeDownloadSlot: LocalModelSlot?
    private(set) var downloadPhase: ModelDownloadPhase = .idle
    private(set) var importStatusMessage: String?

    var isDownloading: Bool { activeDownloadSlot != nil }

    @ObservationIgnored private var cachedCoreMLVisual: CoreMLVisualPrivacyDetector?
    @ObservationIgnored private var cachedCoreMLNER: CoreMLChinesePIINEREngine?
    @ObservationIgnored private var activeDownloadTask: URLSessionDownloadTask?
    @ObservationIgnored private var activeDownloadDelegate: ModelDownloadDelegate?
    @ObservationIgnored var customNERProvider: (any OnDevicePIINERProtocol)?

    init(bundle: Bundle = .main, storageRoot: URL? = nil, defaults: UserDefaults = .standard) {
        self.bundle = bundle
        self.defaults = defaults
        if let storageRoot {
            self.storageRoot = storageRoot
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(filePath: NSTemporaryDirectory())
            self.storageRoot = appSupport.appending(path: "QuickCover/OfflineModels", directoryHint: .isDirectory)
        }

        self.ocrEngineMode = defaults.string(forKey: Self.ocrModeKey).flatMap(OCREngineMode.init(rawValue:)) ?? .hybridSmart
        self.isVisualCoreMLEnabled = defaults.object(forKey: Self.visualEnabledKey) == nil ? true : defaults.bool(forKey: Self.visualEnabledKey)
        self.isChineseNEREnabled = defaults.object(forKey: Self.nerEnabledKey) == nil ? true : defaults.bool(forKey: Self.nerEnabledKey)
        refreshStates()
    }

    func offlineDirectory(for slot: LocalModelSlot) -> URL {
        storageRoot.appending(path: slot.rawValue, directoryHint: .isDirectory)
    }

    func refreshStates() {
        // 1. PaddleOCR Mobile slot (offline import overrides bundle, otherwise bundled ready)
        let ocrDir = offlineDirectory(for: .paddleOCR)
        if FileManager.default.fileExists(atPath: ocrDir.appending(path: "QuickCoverPPOCRDet.mlmodelc").path) &&
           FileManager.default.fileExists(atPath: ocrDir.appending(path: "QuickCoverPPOCRRec.mlmodelc").path) {
            paddleOCRSlotState = .downloadedReady(bytes: Self.directorySize(at: ocrDir))
        } else if PaddleOCRCoreMLEngine.shared.isReady(bundle: bundle) {
            paddleOCRSlotState = .bundledReady
        } else {
            paddleOCRSlotState = .notDownloaded
        }

        // 2. Visual privacy detector slot
        let visDir = offlineDirectory(for: .visualPrivacyDetector)
        let offlineVis = visDir.appending(path: LocalModelSlot.visualPrivacyDetector.fileName)
        if FileManager.default.fileExists(atPath: offlineVis.path) {
            visualSlotState = .downloadedReady(bytes: Self.directorySize(at: visDir))
            cachedCoreMLVisual = CoreMLVisualPrivacyDetector(modelURL: offlineVis)
        } else if let bundledVisual = resolveBundledModelURL(for: .visualPrivacyDetector) {
            visualSlotState = .bundledReady
            cachedCoreMLVisual = CoreMLVisualPrivacyDetector(modelURL: bundledVisual)
        } else {
            visualSlotState = .heuristicFallback
            cachedCoreMLVisual = nil
        }

        // 3. Chinese PII NER slot
        let nerDir = offlineDirectory(for: .chinesePIINER)
        let offlineNER = nerDir.appending(path: LocalModelSlot.chinesePIINER.fileName)
        let hasVocab = FileManager.default.fileExists(atPath: nerDir.appending(path: "vocab.txt").path)
        let hasLabels = FileManager.default.fileExists(atPath: nerDir.appending(path: "labels.json").path)
        if FileManager.default.fileExists(atPath: offlineNER.path), hasVocab, hasLabels {
            nerSlotState = .downloadedReady(bytes: Self.directorySize(at: nerDir))
            cachedCoreMLNER = CoreMLChinesePIINEREngine(modelDirectory: nerDir)
        } else if let bundledNER = resolveBundledModelURL(for: .chinesePIINER),
                  bundle.url(forResource: "vocab", withExtension: "txt") != nil {
            nerSlotState = .bundledReady
            cachedCoreMLNER = CoreMLChinesePIINEREngine(modelDirectory: bundledNER.deletingLastPathComponent())
        } else {
            nerSlotState = .notDownloaded
            cachedCoreMLNER = nil
        }
    }

    func state(for slot: LocalModelSlot) -> LocalModelState {
        switch slot {
        case .paddleOCR: paddleOCRSlotState
        case .visualPrivacyDetector: visualSlotState
        case .chinesePIINER: nerSlotState
        }
    }

    nonisolated func activeVisualDetector() -> any VisualPrivacyDetectorProtocol {
        let enabled = UserDefaults.standard.object(forKey: Self.visualEnabledKey) as? Bool ?? true
        guard enabled else { return HeuristicVisualPrivacyDetector() }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(filePath: NSTemporaryDirectory())
        let offlineURL = appSupport.appending(path: "QuickCover/OfflineModels/\(LocalModelSlot.visualPrivacyDetector.rawValue)/\(LocalModelSlot.visualPrivacyDetector.fileName)")
        if FileManager.default.fileExists(atPath: offlineURL.path) {
            return CoreMLVisualPrivacyDetector(modelURL: offlineURL)
        }
        if let url = Self.findBundledURL(for: .visualPrivacyDetector, in: .main) {
            return CoreMLVisualPrivacyDetector(modelURL: url)
        }
        return HeuristicVisualPrivacyDetector()
    }

    func activeNERProviderSnapshot() -> (any OnDevicePIINERProtocol)? {
        if let customNERProvider { return customNERProvider }
        guard isChineseNEREnabled else { return nil }
        return cachedCoreMLNER
    }

    /// Imports an offline model pack (`.zip`, `.mlpackage`, `.mlmodelc`, or folder) completely locally.
    func importOfflinePackage(from sourceURL: URL, for slot: LocalModelSlot, expectedSHA256: String? = nil) async throws {
        isImporting = true
        defer { isImporting = false }

        let needsSecurityScope = sourceURL.startAccessingSecurityScopedResource()
        defer { if needsSecurityScope { sourceURL.stopAccessingSecurityScopedResource() } }

        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            throw LocalModelImportError.accessDenied
        }
        if let expectedSHA256, !Self.verifySHA256(fileURL: sourceURL, expectedHex: expectedSHA256) {
            throw LocalModelImportError.sha256Mismatch
        }

        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appending(path: "qc_model_import_\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        if Self.isZipArchive(at: sourceURL) {
            try Self.unzip(fileAt: sourceURL, to: stagingDir)
        } else {
            let dest = stagingDir.appending(path: sourceURL.lastPathComponent)
            try fm.copyItem(at: sourceURL, to: dest)
        }

        // Compile any .mlpackage bundles found inside staging into .mlmodelc, copy precompiled .mlmodelc, and keep auxiliary files (.txt/.json).
        let targetDir = offlineDirectory(for: slot)
        let tempOutput = fm.temporaryDirectory.appending(path: "qc_model_ready_\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: tempOutput, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempOutput) }

        var compiledCount = 0
        let candidates = Self.collectImportCandidates(in: stagingDir)

        for compiledURL in candidates.compiledModels {
            let finalURL = tempOutput.appending(path: compiledURL.lastPathComponent)
            if fm.fileExists(atPath: finalURL.path) { try fm.removeItem(at: finalURL) }
            try fm.copyItem(at: compiledURL, to: finalURL)
            compiledCount += 1
        }

        for packageURL in candidates.packages {
            let compiledTemp = try await MLModel.compileModel(at: packageURL)
            let baseName = packageURL.deletingPathExtension().lastPathComponent
            let finalURL = tempOutput.appending(path: "\(baseName).mlmodelc")
            if fm.fileExists(atPath: finalURL.path) { try fm.removeItem(at: finalURL) }
            try fm.moveItem(at: compiledTemp, to: finalURL)
            compiledCount += 1
        }

        for auxURL in candidates.auxiliaryFiles {
            let finalURL = tempOutput.appending(path: auxURL.lastPathComponent)
            try? fm.removeItem(at: finalURL)
            try fm.copyItem(at: auxURL, to: finalURL)
        }

        guard compiledCount > 0 else {
            let foundList = candidates.auxiliaryFiles.map(\.lastPathComponent).joined(separator: ", ")
            throw LocalModelImportError.invalidPackageStructure(
                detail: foundList.isEmpty ? "empty staging" : "no .mlmodelc/.mlpackage; files: \(foundList)"
            )
        }

        // Slot-specific structural validation
        if slot == .chinesePIINER {
            var missing: [String] = []
            if !fm.fileExists(atPath: tempOutput.appending(path: "vocab.txt").path) { missing.append("vocab.txt") }
            if !fm.fileExists(atPath: tempOutput.appending(path: "labels.json").path) { missing.append("labels.json") }
            if !fm.fileExists(atPath: tempOutput.appending(path: LocalModelSlot.chinesePIINER.fileName).path) {
                missing.append(LocalModelSlot.chinesePIINER.fileName)
            }
            guard missing.isEmpty else {
                throw LocalModelImportError.invalidPackageStructure(detail: "missing \(missing.joined(separator: ", "))")
            }
        } else if slot == .paddleOCR {
            var missing: [String] = []
            if !fm.fileExists(atPath: tempOutput.appending(path: "QuickCoverPPOCRDet.mlmodelc").path) {
                missing.append("QuickCoverPPOCRDet.mlmodelc")
            }
            if !fm.fileExists(atPath: tempOutput.appending(path: "QuickCoverPPOCRRec.mlmodelc").path) {
                missing.append("QuickCoverPPOCRRec.mlmodelc")
            }
            guard missing.isEmpty else {
                throw LocalModelImportError.invalidPackageStructure(detail: "missing \(missing.joined(separator: ", "))")
            }
        }

        try fm.createDirectory(at: storageRoot, withIntermediateDirectories: true)
        if fm.fileExists(atPath: targetDir.path) {
            try fm.removeItem(at: targetDir)
        }
        try fm.moveItem(at: tempOutput, to: targetDir)
        PaddleOCRCoreMLEngine.shared.releaseCachedModels()
        refreshStates()
    }

    /// Explicit user-initiated download of an official model pack with live progress and mandatory SHA-256 verification.
    func downloadOfficialPack(for slot: LocalModelSlot) async throws {
        guard let pack = slot.remotePack else {
            throw LocalModelImportError.downloadUnavailable
        }
        guard !isDownloading && !isImporting else { return }

        activeDownloadSlot = slot
        let expectedBytes = Int64(pack.sizeMB * 1_000_000)
        downloadPhase = .downloading(progress: 0, receivedBytes: 0, totalBytes: expectedBytes)

        defer {
            activeDownloadSlot = nil
            downloadPhase = .idle
            activeDownloadTask = nil
            activeDownloadDelegate = nil
        }

        let downloadedZipURL: URL = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let delegate = ModelDownloadDelegate(
                    onProgress: { [weak self] received, total in
                        Task { @MainActor [weak self] in
                            guard let self, self.activeDownloadSlot == slot else { return }
                            let denom = total > 0 ? total : expectedBytes
                            let fraction = denom > 0 ? min(max(Double(received) / Double(denom), 0), 1) : 0
                            self.downloadPhase = .downloading(
                                progress: fraction,
                                receivedBytes: received,
                                totalBytes: denom
                            )
                        }
                    },
                    onFinish: { result in
                        continuation.resume(with: result)
                    }
                )
                self.activeDownloadDelegate = delegate
                let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
                let task = session.downloadTask(with: pack.url)
                self.activeDownloadTask = task
                task.resume()
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelDownload()
            }
        }
        defer { try? FileManager.default.removeItem(at: downloadedZipURL) }

        downloadPhase = .verifyingAndCompiling
        try await importOfflinePackage(from: downloadedZipURL, for: slot, expectedSHA256: pack.expectedSHA256)
    }

    /// Cancels an active user-initiated model download cleanly.
    func cancelDownload() {
        activeDownloadTask?.cancel()
    }

    /// Explicit user-initiated download helper with mandatory SHA-256 verification.
    func downloadOfflinePackage(from remoteURL: URL, for slot: LocalModelSlot, expectedSHA256: String) async throws {
        let (tempFile, _) = try await URLSession.shared.download(from: remoteURL)
        defer { try? FileManager.default.removeItem(at: tempFile) }
        try await importOfflinePackage(from: tempFile, for: slot, expectedSHA256: expectedSHA256)
    }

    /// Checks either `.zip` extension or standard ZIP magic header (`PK\x03\x04`) so `.tmp` download files unpack properly.
    nonisolated static func isZipArchive(at url: URL) -> Bool {
        if url.pathExtension.lowercased() == "zip" {
            return true
        }
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let magic = try? handle.read(upToCount: 4), magic.count == 4 else { return false }
        return magic[0] == 0x50 && magic[1] == 0x4B && magic[2] == 0x03 && magic[3] == 0x04
    }

    func removeDownloadedModel(_ slot: LocalModelSlot) {
        let target = offlineDirectory(for: slot)
        try? FileManager.default.removeItem(at: target)
        if slot == .paddleOCR { PaddleOCRCoreMLEngine.shared.releaseCachedModels() }
        if slot == .chinesePIINER { cachedCoreMLNER?.releaseCachedModel() }
        if slot == .visualPrivacyDetector { cachedCoreMLVisual?.releaseCachedModel() }
        refreshStates()
    }

    /// Releases cached MLModel weights from memory (e.g., on memory warning or leaving editor).
    func releaseMemoryCaches() {
        cachedCoreMLVisual?.releaseCachedModel()
        cachedCoreMLNER?.releaseCachedModel()
        PaddleOCRCoreMLEngine.shared.releaseCachedModels()
    }

    /// Verifies an offline model file against an expected lowercase hex SHA-256 digest before activation.
    nonisolated static func verifySHA256(fileURL: URL, expectedHex: String) -> Bool {
        guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else { return false }
        let digest = SHA256.hash(data: data)
        let actual = digest.map { String(format: "%02x", $0) }.joined()
        return actual.caseInsensitiveCompare(expectedHex) == .orderedSame
    }

    // MARK: - Pure Swift ZIP Extractor (Apple Compression framework)

    /// Extracts standard STORED (method 0) and DEFLATED (method 8) ZIP archives using built-in `Compression`.
    nonisolated static func unzip(fileAt zipURL: URL, to destinationDir: URL) throws {
        let data = try Data(contentsOf: zipURL, options: .mappedIfSafe)
        guard data.count >= 22 else { throw LocalModelImportError.zipExtractionFailed }

        func readUInt16(_ offset: Int) -> UInt16 {
            UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
        }
        func readUInt32(_ offset: Int) -> UInt32 {
            UInt32(data[offset]) | (UInt32(data[offset + 1]) << 8) | (UInt32(data[offset + 2]) << 16) | (UInt32(data[offset + 3]) << 24)
        }

        // Locate End of Central Directory (0x06054b50)
        var eocdOffset: Int?
        let minSearch = max(0, data.count - 65557)
        for i in stride(from: data.count - 22, through: minSearch, by: -1) {
            if readUInt32(i) == 0x06054B50 {
                eocdOffset = i
                break
            }
        }
        guard let eocd = eocdOffset else { throw LocalModelImportError.zipExtractionFailed }
        let totalEntries = Int(readUInt16(eocd + 10))
        var cdOffset = Int(readUInt32(eocd + 16))
        let fm = FileManager.default
        let destRoot = destinationDir.resolvingSymlinksInPath().standardizedFileURL
        let destPrefix = destRoot.path.hasSuffix("/") ? destRoot.path : destRoot.path + "/"
        var extractedFileCount = 0

        for _ in 0..<totalEntries {
            guard cdOffset + 46 <= data.count, readUInt32(cdOffset) == 0x02014B50 else {
                throw LocalModelImportError.zipExtractionFailed
            }
            let method = readUInt16(cdOffset + 10)
            let compSize = Int(readUInt32(cdOffset + 20))
            let uncompSize = Int(readUInt32(cdOffset + 24))
            let nameLen = Int(readUInt16(cdOffset + 28))
            let extraLen = Int(readUInt16(cdOffset + 30))
            let commentLen = Int(readUInt16(cdOffset + 32))
            let localHeaderOffset = Int(readUInt32(cdOffset + 42))

            guard cdOffset + 46 + nameLen <= data.count,
                  let rawName = String(data: data[(cdOffset + 46)..<(cdOffset + 46 + nameLen)], encoding: .utf8) else {
                throw LocalModelImportError.zipExtractionFailed
            }
            cdOffset += 46 + nameLen + extraLen + commentLen

            let entryName = rawName.replacingOccurrences(of: "\\", with: "/")
            let segments = entryName.split(separator: "/").map(String.init).filter { !$0.isEmpty && $0 != "." }
            guard !segments.isEmpty else { continue }
            if segments.contains("__MACOSX") || segments.contains("..") { continue }

            var targetURL = destRoot
            for segment in segments {
                targetURL.append(path: segment)
            }
            targetURL = targetURL.standardizedFileURL

            if entryName.hasSuffix("/") {
                guard targetURL.path == destRoot.path || targetURL.path.hasPrefix(destPrefix) else { continue }
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                continue
            }
            guard targetURL.path.hasPrefix(destPrefix) else { continue }

            guard localHeaderOffset + 30 <= data.count, readUInt32(localHeaderOffset) == 0x04034B50 else {
                throw LocalModelImportError.zipExtractionFailed
            }
            let lhNameLen = Int(readUInt16(localHeaderOffset + 26))
            let lhExtraLen = Int(readUInt16(localHeaderOffset + 28))
            let payloadStart = localHeaderOffset + 30 + lhNameLen + lhExtraLen
            let payloadEnd = payloadStart + compSize
            guard payloadEnd <= data.count else { throw LocalModelImportError.zipExtractionFailed }

            try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let compressedSlice = data[payloadStart..<payloadEnd]

            if method == 0 {
                try compressedSlice.write(to: targetURL)
            } else if method == 8 {
                if uncompSize == 0 {
                    try Data().write(to: targetURL)
                } else {
                    var outBuffer = Data(count: uncompSize)
                    let decodedCount = compressedSlice.withUnsafeBytes { srcPtr in
                        outBuffer.withUnsafeMutableBytes { dstPtr in
                            guard let srcBase = srcPtr.bindMemory(to: UInt8.self).baseAddress,
                                  let dstBase = dstPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                            return compression_decode_buffer(dstBase, uncompSize, srcBase, compSize, nil, COMPRESSION_ZLIB)
                        }
                    }
                    guard decodedCount == uncompSize else { throw LocalModelImportError.zipExtractionFailed }
                    try outBuffer.write(to: targetURL)
                }
            } else {
                throw LocalModelImportError.zipExtractionFailed
            }
            extractedFileCount += 1
        }

        guard extractedFileCount > 0 else {
            throw LocalModelImportError.zipExtractionFailed
        }
    }

    private func resolveBundledModelURL(for slot: LocalModelSlot) -> URL? {
        Self.findBundledURL(for: slot, in: bundle)
    }

    private nonisolated static func findBundledURL(for slot: LocalModelSlot, in bundle: Bundle) -> URL? {
        let base = slot.fileName.replacingOccurrences(of: ".mlmodelc", with: "")
        return bundle.url(forResource: base, withExtension: "mlmodelc")
            ?? bundle.url(forResource: base, withExtension: "mlpackage")
    }

    private nonisolated static func collectImportCandidates(in root: URL) -> (packages: [URL], compiledModels: [URL], auxiliaryFiles: [URL]) {
        let rootExt = root.pathExtension.lowercased()
        if rootExt == "mlpackage" { return ([root], [], []) }
        if rootExt == "mlmodelc" { return ([], [root], []) }

        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], [], [])
        }

        var packages: [URL] = []
        var compiledModels: [URL] = []
        var auxiliaryFiles: [URL] = []

        for child in children.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let ext = child.pathExtension.lowercased()
            if ext == "mlpackage" {
                packages.append(child)
            } else if ext == "mlmodelc" {
                compiledModels.append(child)
            } else if (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                let nested = collectImportCandidates(in: child)
                packages.append(contentsOf: nested.packages)
                compiledModels.append(contentsOf: nested.compiledModels)
                auxiliaryFiles.append(contentsOf: nested.auxiliaryFiles)
            } else if ext == "txt" || ext == "json" {
                auxiliaryFiles.append(child)
            }
        }
        return (packages, compiledModels, auxiliaryFiles)
    }

    private static func directorySize(at url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else {
            return (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) {
                total += Int64(size)
            }
        }
        return total
    }
}

/// Bridges `URLSessionDownloadDelegate` progress & atomic file relocation back to `LocalModelManager`.
private final class ModelDownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Int64, Int64) -> Void
    private let onFinish: @Sendable (Result<URL, any Error>) -> Void
    private let lock = NSLock()
    private var completed = false

    init(
        onProgress: @escaping @Sendable (Int64, Int64) -> Void,
        onFinish: @escaping @Sendable (Result<URL, any Error>) -> Void
    ) {
        self.onProgress = onProgress
        self.onFinish = onFinish
    }

    private func completeOnce(_ result: Result<URL, any Error>) {
        lock.lock()
        let shouldFire = !completed
        completed = true
        lock.unlock()
        if shouldFire {
            onFinish(result)
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        onProgress(totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            completeOnce(.failure(LocalModelImportError.httpError(statusCode: http.statusCode)))
            return
        }
        let dest = FileManager.default.temporaryDirectory.appending(path: "qc_dl_\(UUID().uuidString).zip")
        do {
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: location, to: dest)
            completeOnce(.success(dest))
        } catch {
            completeOnce(.failure(error))
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: (any Error)?
    ) {
        defer { session.finishTasksAndInvalidate() }
        if let error {
            if let urlError = error as? URLError, urlError.code == .cancelled {
                completeOnce(.failure(LocalModelImportError.cancelled))
            } else {
                completeOnce(.failure(error))
            }
        } else {
            completeOnce(.failure(LocalModelImportError.downloadUnavailable))
        }
    }
}
