import SwiftUI
import UniformTypeIdentifiers

/// Native Apple iOS 26 Settings view for 100% offline OCR engines, local CoreML model packs,
/// built-in on-device privacy capabilities, and user-defined privacy dictionaries.
struct PrivacyDictionarySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var wordStore = CustomWordListStore.shared
    @State private var modelManager = LocalModelManager.shared
    var embeddedInNavigation = false

    var body: some View {
        Group {
            if embeddedInNavigation {
                formContent
            } else {
                NavigationStack {
                    formContent
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("4.9.1") { dismiss() }
                            }
                        }
                }
            }
        }
        .navigationTitle("settings.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var formContent: some View {
        Form {
            Section {
                SettingsHeroHeader(
                    systemName: "lock.shield.fill",
                    tint: Theme.accent,
                    titleKey: "privacy.dictTitle",
                    subtitleKey: "engine.heroSubtitle",
                    badgeKey: "engine.offlineBadge"
                )
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 4, trailing: 16))

            Section {
                ForEach(OCREngineMode.allCases) { mode in
                    let isSelected = modelManager.ocrEngineMode == mode
                    Button {
                        modelManager.ocrEngineMode = mode
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.titleKey)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                Text(mode.subtitleKey)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Theme.accent)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.vertical, 1)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            } header: {
                Text("engine.ocrSectionTitle")
            } footer: {
                Text(modelManager.ocrEngineMode.footerKey)
            }

            Section {
                ForEach(LocalModelSlot.allCases) { slot in
                    NavigationLink {
                        ModelPackDetailView(slot: slot, modelManager: modelManager)
                    } label: {
                        modelSlotRow(for: slot)
                    }
                }
            } header: {
                Text("engine.modelsSectionTitle")
            }

            Section {
                capabilityRow(
                    icon: "rectangle.3.group.fill",
                    tint: .blue,
                    titleKey: "engine.layoutTitle",
                    valueText: L10n.text("engine.statusReady")
                )

                capabilityRow(
                    icon: "sparkles",
                    tint: .purple,
                    usesIntelligenceGradient: true,
                    titleKey: "engine.aiTitle",
                    valueText: AppleIntelligenceAdvisor.isAppleIntelligenceAvailable
                        ? L10n.text("engine.appleIntelligenceReady")
                        : L10n.text("engine.localContextReady")
                )
            } header: {
                Text("engine.builtinSectionTitle")
            } footer: {
                Text("engine.sectionFooter")
            }

            Section {
                NavigationLink {
                    CustomWordListDetailView(mode: .alwaysMask, wordStore: wordStore)
                } label: {
                    dictionaryRow(
                        icon: "eye.slash.fill",
                        tint: .pink,
                        titleKey: "privacy.alwaysHeader",
                        count: wordStore.alwaysMaskWords.count
                    )
                }

                NavigationLink {
                    CustomWordListDetailView(mode: .neverMask, wordStore: wordStore)
                } label: {
                    dictionaryRow(
                        icon: "checkmark.shield.fill",
                        tint: .green,
                        titleKey: "privacy.neverHeader",
                        count: wordStore.neverMaskWords.count
                    )
                }
            } header: {
                Text("privacy.dictionarySectionTitle")
            }
        }
        .sensoryFeedback(.selection, trigger: modelManager.ocrEngineMode)
    }

    private func modelSlotRow(for slot: LocalModelSlot) -> some View {
        let state = modelManager.state(for: slot)
        let isHighlighted = modelManager.activeDownloadSlot == slot || (state == .notDownloaded && slot.remotePack != nil)
        return HStack(spacing: 12) {
            SettingsIconBadge(systemName: slot.systemImage, tint: slot.tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(slot.shortTitleKey)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(verbatim: slot.compactSizeSubtitle(state: state))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

            Spacer(minLength: 8)

            Text(verbatim: slot.trailingStatusText(modelManager: modelManager, state: state))
                .font(.subheadline.weight(isHighlighted ? .medium : .regular))
                .foregroundStyle(isHighlighted ? Theme.accent : .secondary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 1)
    }

    private func capabilityRow(
        icon: String,
        tint: Color,
        usesIntelligenceGradient: Bool = false,
        titleKey: LocalizedStringKey,
        valueText: String
    ) -> some View {
        HStack(spacing: 12) {
            SettingsIconBadge(
                systemName: icon,
                tint: tint,
                usesIntelligenceGradient: usesIntelligenceGradient
            )

            Text(titleKey)
                .font(.body)
                .foregroundStyle(.primary)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

            Spacer(minLength: 8)

            Text(verbatim: valueText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 1)
    }

    private func dictionaryRow(
        icon: String,
        tint: Color,
        titleKey: LocalizedStringKey,
        count: Int
    ) -> some View {
        HStack(spacing: 12) {
            SettingsIconBadge(systemName: icon, tint: tint)

            Text(titleKey)
                .font(.body)
                .foregroundStyle(.primary)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

            Spacer(minLength: 8)

            Text(verbatim: "\(count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 1)
    }
}

// MARK: - Model Pack Detail Screen

private struct ModelPackDetailView: View {
    let slot: LocalModelSlot
    @Bindable var modelManager: LocalModelManager

    @State private var isImporterPresented = false
    @State private var showsRemoveConfirm = false
    @State private var importFeedback: (isError: Bool, message: String)?
    @State private var successTrigger = 0
    @State private var errorTrigger = 0

    private var state: LocalModelState {
        modelManager.state(for: slot)
    }

    private var importContentTypes: [UTType] {
        [.zip, .folder, .item]
    }

    private var importActionKey: LocalizedStringKey {
        switch state {
        case .notDownloaded, .heuristicFallback:
            slot.remotePack != nil ? "engine.detail.importLocalFallback" : "engine.importButton"
        case .bundledReady, .downloadedReady:
            "engine.detail.replaceButton"
        }
    }

    private var isDownloadingThisSlot: Bool {
        modelManager.activeDownloadSlot == slot
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    SettingsHeroBadge(systemName: slot.systemImage, tint: slot.tint, size: 56)
                        .padding(.bottom, 2)
                        .accessibilityHidden(true)

                    Text(slot.shortTitleKey)
                        .font(.title2.bold())
                        .foregroundStyle(.primary)

                    Text(slot.detailDescriptionKey)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 4, trailing: 16))

            if slot == .paddleOCR {
                Section {
                    LabeledContent("engine.ocrModeLabel") {
                        Text(modelManager.ocrEngineMode.titleKey)
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("engine.detail.paddleNote")
                }
            } else if state != .notDownloaded {
                Section {
                    Toggle("engine.detail.enableToggle", isOn: toggleBinding(for: slot))
                }
            }

            Section("engine.detail.specsHeader") {
                LabeledContent("engine.detail.statusLabel") {
                    Text(verbatim: state.detailedLabel)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("engine.detail.storageLabel") {
                    Text(verbatim: slot.formattedStorage(for: state))
                        .foregroundStyle(.secondary)
                }
                LabeledContent("engine.detail.formatLabel") {
                    Text(verbatim: ".zip / .mlpackage / .mlmodelc")
                        .foregroundStyle(.secondary)
                }
                LabeledContent("engine.detail.privacyLabel") {
                    Text("engine.detail.privacyValue")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                if let remotePack = slot.remotePack {
                    if isDownloadingThisSlot {
                        downloadProgressBlock(phase: modelManager.downloadPhase, fallbackTotalMB: remotePack.sizeMB)
                    } else {
                        Button {
                            startOfficialDownload()
                        } label: {
                            Label(
                                state == .notDownloaded ? "engine.detail.downloadButton" : "engine.detail.redownloadButton",
                                systemImage: "arrow.down.circle.fill"
                            )
                            .foregroundStyle(Theme.accent)
                            .fontWeight(.medium)
                        }
                        .disabled(modelManager.isDownloading || modelManager.isImporting)
                    }
                }

                if !isDownloadingThisSlot {
                    Button {
                        isImporterPresented = true
                    } label: {
                        HStack {
                            Label(importActionKey, systemImage: "square.and.arrow.down")
                            Spacer()
                            if modelManager.isImporting {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                    }
                    .disabled(modelManager.isDownloading || modelManager.isImporting)
                }

                if let remotePack = slot.remotePack {
                    Link(destination: remotePack.releasePageURL) {
                        Label("engine.detail.openReleasePage", systemImage: "safari")
                    }
                }

                if case .downloadedReady = state, !isDownloadingThisSlot {
                    Button(role: .destructive) {
                        showsRemoveConfirm = true
                    } label: {
                        Label("engine.removeButton", systemImage: "trash")
                    }
                }

                if let importFeedback {
                    Label(
                        importFeedback.message,
                        systemImage: importFeedback.isError
                            ? "exclamationmark.triangle.fill"
                            : "checkmark.circle.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(importFeedback.isError ? .red : .green)
                }
            } header: {
                Text("engine.detail.actionsHeader")
            } footer: {
                if slot.remotePack != nil {
                    Text("engine.detail.nerDownloadFooter")
                }
            }
        }
        .navigationTitle(slot.shortTitleKey)
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: importContentTypes,
            allowsMultipleSelection: false
        ) { result in
            handleImportResult(result)
        }
        .confirmationDialog(
            "engine.detail.removeConfirmTitle",
            isPresented: $showsRemoveConfirm,
            titleVisibility: .visible
        ) {
            Button("engine.detail.removeConfirmAction", role: .destructive) {
                modelManager.removeDownloadedModel(slot)
                importFeedback = (false, L10n.text("engine.removedOffline"))
                successTrigger += 1
            }
        }
        .sensoryFeedback(.success, trigger: successTrigger)
        .sensoryFeedback(.error, trigger: errorTrigger)
    }

    @ViewBuilder
    private func downloadProgressBlock(phase: ModelDownloadPhase, fallbackTotalMB: Double) -> some View {
        switch phase {
        case .idle:
            EmptyView()
        case .downloading(let progress, let receivedBytes, let totalBytes):
            let displayTotal = totalBytes > 0 ? totalBytes : Int64(fallbackTotalMB * 1_000_000)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("engine.detail.downloading")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text(
                        verbatim: "\(ByteCountFormatter.string(fromByteCount: receivedBytes, countStyle: .file)) / \(ByteCountFormatter.string(fromByteCount: displayTotal, countStyle: .file))"
                    )
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                ProgressView(value: progress)
                    .tint(Theme.accent)
            }
            .padding(.vertical, 2)

            Button("engine.detail.cancelDownload", role: .cancel) {
                modelManager.cancelDownload()
            }
        case .verifyingAndCompiling:
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("engine.detail.verifyingAndCompiling")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }

    private func toggleBinding(for slot: LocalModelSlot) -> Binding<Bool> {
        switch slot {
        case .visualPrivacyDetector:
            $modelManager.isVisualCoreMLEnabled
        case .chinesePIINER:
            $modelManager.isChineseNEREnabled
        case .paddleOCR:
            .constant(true)
        }
    }

    private func startOfficialDownload() {
        importFeedback = nil
        Task { @MainActor in
            do {
                try await modelManager.downloadOfficialPack(for: slot)
                importFeedback = (false, L10n.text("engine.importSuccess"))
                successTrigger += 1
            } catch let err as LocalModelImportError where err == .cancelled {
                importFeedback = (false, err.localizedDescription)
            } catch {
                importFeedback = (true, error.localizedDescription)
                errorTrigger += 1
            }
        }
    }

    private func handleImportResult(_ result: Result<[URL], any Error>) {
        switch result {
        case .failure(let error):
            importFeedback = (true, error.localizedDescription)
            errorTrigger += 1
        case .success(let urls):
            guard let url = urls.first else { return }
            Task { @MainActor in
                do {
                    try await modelManager.importOfflinePackage(from: url, for: slot)
                    importFeedback = (false, L10n.text("engine.importSuccess"))
                    successTrigger += 1
                } catch {
                    importFeedback = (true, error.localizedDescription)
                    errorTrigger += 1
                }
            }
        }
    }
}

// MARK: - Custom Dictionary Detail Screen

private struct CustomWordListDetailView: View {
    enum Mode {
        case alwaysMask
        case neverMask

        var titleKey: LocalizedStringKey {
            switch self {
            case .alwaysMask: "privacy.alwaysHeader"
            case .neverMask: "privacy.neverHeader"
            }
        }

        var placeholderKey: LocalizedStringKey {
            switch self {
            case .alwaysMask: "privacy.alwaysPlaceholder"
            case .neverMask: "privacy.neverPlaceholder"
            }
        }

        var emptyTitleKey: LocalizedStringKey {
            switch self {
            case .alwaysMask: "privacy.alwaysEmptyTitle"
            case .neverMask: "privacy.neverEmptyTitle"
            }
        }

        var emptyBodyKey: LocalizedStringKey {
            switch self {
            case .alwaysMask: "privacy.alwaysEmpty"
            case .neverMask: "privacy.neverEmpty"
            }
        }

        var footerKey: LocalizedStringKey {
            switch self {
            case .alwaysMask: "privacy.alwaysFooter"
            case .neverMask: "privacy.neverFooter"
            }
        }

        var emptySystemImage: String {
            switch self {
            case .alwaysMask: "eye.slash"
            case .neverMask: "checkmark.shield"
            }
        }
    }

    let mode: Mode
    let wordStore: CustomWordListStore

    @State private var draftWord = ""
    @State private var addTrigger = 0

    private var words: [String] {
        switch mode {
        case .alwaysMask: wordStore.alwaysMaskWords
        case .neverMask: wordStore.neverMaskWords
        }
    }

    private var canAddWord: Bool {
        !draftWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    TextField(mode.placeholderKey, text: $draftWord)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit { commitDraftWord() }

                    Button("privacy.addButton") {
                        commitDraftWord()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canAddWord)
                }
            }

            if words.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label(mode.emptyTitleKey, systemImage: mode.emptySystemImage)
                    } description: {
                        Text(mode.emptyBodyKey)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(words, id: \.self) { word in
                        Text(verbatim: word)
                    }
                    .onDelete { offsets in
                        switch mode {
                        case .alwaysMask: wordStore.removeAlwaysMask(at: offsets)
                        case .neverMask: wordStore.removeNeverMask(at: offsets)
                        }
                    }
                } footer: {
                    Text(mode.footerKey)
                }
            }
        }
        .navigationTitle(mode.titleKey)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !words.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
        }
        .sensoryFeedback(.success, trigger: addTrigger)
    }

    private func commitDraftWord() {
        guard canAddWord else { return }
        switch mode {
        case .alwaysMask: wordStore.addAlwaysMask(draftWord)
        case .neverMask: wordStore.addNeverMask(draftWord)
        }
        draftWord = ""
        addTrigger += 1
    }
}

// MARK: - Apple Settings Visual Primitives

private struct SettingsIconBadge: View {
    let systemName: String
    let tint: Color
    var usesIntelligenceGradient = false
    @ScaledMetric private var size: CGFloat = 29

    var body: some View {
        let clamped = min(size, 36)
        ZStack {
            RoundedRectangle(cornerRadius: clamped * 0.24, style: .continuous)
                .fill(
                    usesIntelligenceGradient
                        ? AnyShapeStyle(AppleIntelligencePalette.linearGradient)
                        : AnyShapeStyle(tint.gradient)
                )

            Image(systemName: systemName)
                .font(.system(size: clamped * 0.52, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: clamped, height: clamped)
        .accessibilityHidden(true)
    }
}

private struct SettingsHeroBadge: View {
    let systemName: String
    let tint: Color
    var size: CGFloat = 56

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.46, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                tint.opacity(0.14),
                in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            )
    }
}

private struct SettingsHeroHeader: View {
    let systemName: String
    let tint: Color
    let titleKey: LocalizedStringKey
    let subtitleKey: LocalizedStringKey
    let badgeKey: LocalizedStringKey
    @ScaledMetric private var emblemSize: CGFloat = 56

    var body: some View {
        let clamped = min(emblemSize, 68)
        VStack(spacing: 8) {
            SettingsHeroBadge(systemName: systemName, tint: tint, size: clamped)
                .padding(.bottom, 2)
                .accessibilityHidden(true)

            Text(titleKey)
                .font(.title2.bold())
                .foregroundStyle(.primary)

            Text(subtitleKey)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            Label(badgeKey, systemImage: "checkmark.shield.fill")
                .font(.caption.weight(.medium))
                .foregroundStyle(.green)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.green.opacity(0.12), in: Capsule())
                .padding(.top, 2)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Presentation Metadata Helpers

private extension OCREngineMode {
    var titleKey: LocalizedStringKey {
        switch self {
        case .visionOnly: "engine.ocrMode.visionOnly"
        case .hybridSmart: "engine.ocrMode.hybridSmart"
        case .hybridAlways: "engine.ocrMode.hybridAlways"
        }
    }

    var subtitleKey: LocalizedStringKey {
        switch self {
        case .visionOnly: "engine.ocrModeSub.visionOnly"
        case .hybridSmart: "engine.ocrModeSub.hybridSmart"
        case .hybridAlways: "engine.ocrModeSub.hybridAlways"
        }
    }

    var footerKey: LocalizedStringKey {
        switch self {
        case .visionOnly: "engine.ocrModeDesc.visionOnly"
        case .hybridSmart: "engine.ocrModeDesc.hybridSmart"
        case .hybridAlways: "engine.ocrModeDesc.hybridAlways"
        }
    }
}

private extension LocalModelSlot {
    var systemImage: String {
        switch self {
        case .paddleOCR: "text.viewfinder"
        case .visualPrivacyDetector: "car.fill"
        case .chinesePIINER: "cpu.fill"
        }
    }

    var tint: Color {
        switch self {
        case .paddleOCR: .teal
        case .visualPrivacyDetector: .orange
        case .chinesePIINER: .indigo
        }
    }

    var shortTitleKey: LocalizedStringKey {
        switch self {
        case .paddleOCR: "engine.slotShort.paddleOCR"
        case .visualPrivacyDetector: "engine.slotShort.visual"
        case .chinesePIINER: "engine.slotShort.ner"
        }
    }

    var detailDescriptionKey: LocalizedStringKey {
        switch self {
        case .paddleOCR: "engine.slotDesc.paddleOCR"
        case .visualPrivacyDetector: "engine.slotDesc.visual"
        case .chinesePIINER: "engine.slotDesc.ner"
        }
    }

    func formattedStorage(for state: LocalModelState) -> String {
        if case .downloadedReady(let bytes) = state {
            return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
        return "~\(estimatedSizeMB) MB"
    }

    func compactSizeSubtitle(state: LocalModelState) -> String {
        if self == .chinesePIINER && state == .notDownloaded {
            return L10n.text("engine.nerAvailableSubtitle")
        }
        return "\(formattedStorage(for: state)) · \(state.detailedLabel)"
    }

    @MainActor
    func trailingStatusText(modelManager: LocalModelManager, state: LocalModelState) -> String {
        if modelManager.activeDownloadSlot == self {
            return L10n.text("engine.statusDownloading")
        }
        switch self {
        case .paddleOCR:
            return modelManager.ocrEngineMode == .visionOnly
                ? L10n.text("engine.statusDisabled")
                : L10n.text("engine.statusReady")
        case .visualPrivacyDetector:
            if state == .notDownloaded { return L10n.text("engine.statusNotInstalled") }
            return modelManager.isVisualCoreMLEnabled
                ? L10n.text("engine.statusEnabled")
                : L10n.text("engine.statusDisabled")
        case .chinesePIINER:
            if state == .notDownloaded { return L10n.text("engine.statusDownloadable") }
            return modelManager.isChineseNEREnabled
                ? L10n.text("engine.statusEnabled")
                : L10n.text("engine.statusDisabled")
        }
    }
}

private extension LocalModelState {
    var detailedLabel: String {
        switch self {
        case .bundledReady: L10n.text("engine.bundledReady")
        case .downloadedReady(let bytes):
            "\(L10n.text("engine.importedOffline")) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"
        case .heuristicFallback: L10n.text("engine.heuristicFallback")
        case .notDownloaded: L10n.text("engine.notDownloaded")
        }
    }
}

#Preview("Settings Light") {
    NavigationStack {
        PrivacyDictionarySheet(embeddedInNavigation: true)
    }
    .tint(Theme.accent)
    .preferredColorScheme(.light)
}

#Preview("Settings Dark") {
    NavigationStack {
        PrivacyDictionarySheet(embeddedInNavigation: true)
    }
    .tint(Theme.accent)
    .preferredColorScheme(.dark)
}
