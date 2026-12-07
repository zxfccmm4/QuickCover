import CoreGraphics
import Foundation
import Photos
import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Export actions backed directly by `MaskRenderer` and `LongImageSlicer` without redundant re-encoding.
enum ExportActions {

    /// Saves flattened image data into the Photo Library as a new asset.
    static func saveToPhotos(_ data: Data) async throws {
        try await saveMultipleToPhotos([data])
    }

    /// Saves one or multiple ordered image slices into the Photo Library in a single atomic batch.
    static func saveMultipleToPhotos(_ payloads: [Data]) async throws {
        guard !payloads.isEmpty else { return }
        try await PHPhotoLibrary.shared().performChanges {
            for data in payloads {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }
        }
    }

    /// Requests deletion of the unredacted original screenshot from the Photo Library (triggers native iOS confirmation sheet).
    static func deleteOriginalAsset(localIdentifier: String) async throws -> Bool {
        let fetched = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        guard let asset = fetched.firstObject else { return false }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets([asset] as NSArray)
        }
        let checkAfter = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        return checkAfter.count == 0
    }

    /// Places flattened image or PDF data on the general pasteboard with its exact UTType.
    @MainActor
    static func copy(_ data: Data, fileType: UTType?) {
        let resolved = fileType ?? .png
        UIPasteboard.general.setData(data, forPasteboardType: resolved.identifier)
    }

    /// Places multiple ordered slice images onto the general pasteboard.
    @MainActor
    static func copyMultiple(_ items: [(data: Data, fileType: UTType?)]) {
        guard !items.isEmpty else { return }
        if items.count == 1 {
            copy(items[0].data, fileType: items[0].fileType)
            return
        }
        let dictItems: [[String: Any]] = items.map { entry in
            let typeID = (entry.fileType ?? .png).identifier
            return [typeID: entry.data]
        }
        UIPasteboard.general.items = dictItems
    }

    /// Maps a resolved export UTType to a standard filename extension for system share sheets.
    static func fileExtension(for fileType: UTType?) -> String {
        if fileType == .png { return "png" }
        if fileType == .heic { return "heic" }
        if fileType == .jpeg { return "jpg" }
        if fileType == .pdf { return "pdf" }
        return fileType?.preferredFilenameExtension ?? "jpg"
    }

    /// Writes flattened data to a uniquely named temporary file URL suitable for `UIActivityViewController`.
    static func makeShareFileURL(data: Data, fileType: UTType?, index: Int? = nil) throws -> URL {
        let ext = fileExtension(for: fileType)
        let suffix = index.map { String(format: "-%02d", $0) } ?? ""
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuickCover-\(UUID().uuidString.prefix(8))\(suffix)")
            .appendingPathExtension(ext)
        try data.write(to: url, options: .atomic)
        return url
    }

    /// Writes multiple slice files in sequential order for `UIActivityViewController`.
    static func makeShareFileURLs(items: [(data: Data, fileType: UTType?)]) throws -> [URL] {
        try items.enumerated().map { idx, item in
            try makeShareFileURL(
                data: item.data,
                fileType: item.fileType,
                index: items.count > 1 ? (idx + 1) : nil
            )
        }
    }

    /// Formats byte counts cleanly for live file-size telemetry (e.g., "420 KB" or "1.8 MB").
    static func formattedByteCount(_ bytes: Int) -> String {
        guard bytes > 0 else { return "" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}

/// Native `UIActivityViewController` wrapper presenting one or multiple exported file URLs cleanly on iOS/iPadOS.
struct ShareActivitySheet: UIViewControllerRepresentable {
    let fileURLs: [URL]
    var onComplete: (() -> Void)? = nil

    init(fileURL: URL, onComplete: (() -> Void)? = nil) {
        self.fileURLs = [fileURL]
        self.onComplete = onComplete
    }

    init(fileURLs: [URL], onComplete: (() -> Void)? = nil) {
        self.fileURLs = fileURLs
        self.onComplete = onComplete
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: fileURLs, applicationActivities: nil)
        let urls = fileURLs
        let onComplete = onComplete
        controller.completionWithItemsHandler = { _, _, _, _ in
            for url in urls {
                try? FileManager.default.removeItem(at: url)
            }
            Task { @MainActor in
                onComplete?()
            }
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Concrete PNG `Transferable` payload for iOS `.copyable(_:)` drag/pasteboard interoperability.
struct CoveredImageExport: Transferable, Sendable {
    let picture: PictureSource
    let findings: [Finding]
    let options: MaskRenderer.Options

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { export in
            try await Task.detached(priority: .userInitiated) {
                var pngOptions = export.options
                pngOptions.format = .png
                return try MaskRenderer.encode(
                    export.picture.source,
                    orientation: export.picture.orientation,
                    findings: export.findings,
                    options: pngOptions
                )
            }.value
        }
    }
}
