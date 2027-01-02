import SwiftUI
import UniformTypeIdentifiers
import QSLnoteCore
import QSLnoteShared

public struct MainView: View {
    @Bindable var store: LogbookStore
    @ViewState private var isDropTargeted = false

    public init(store: LogbookStore) {
        self.store = store
    }

    public var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $store.selectedSection) { section in
                Label {
                    HStack {
                        Text(section.title)
                        Spacer()
                        badge(for: section)
                    }
                } icon: {
                    Image(systemName: section.systemImage)
                }
                .tag(section)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(
                min: (200 * store.uiTextSize.scaleFactor).rounded(),
                ideal: (225 * store.uiTextSize.scaleFactor).rounded(),
                max: (270 * store.uiTextSize.scaleFactor).rounded()
            )
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    SidebarGeoPathView(store: store)
                    VStack(alignment: .leading, spacing: 4) {
                        Divider()
                        HStack {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                                .foregroundStyle(.secondary)
                            Text(store.stationProfile.myCallsign.isEmpty ? "自局未設定" : store.stationProfile.myCallsign)
                                .appFont(.caption, weight: .bold, design: .monospaced)
                            Spacer()
                            Text(store.stationProfile.displayTimezone.shortLabel)
                                .appFont(.caption2)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                        }
                        Text("\(store.qsos.count) QSO / \(store.uniqueCallsignCount) 局")
                            .appFont(.caption2)
                            .foregroundStyle(.secondary)
                        if store.wsjtxService.isListening {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 6, height: 6)
                                if let st = store.wsjtxService.latestStatus, st.dialFrequencyHz > 0 {
                                    Text(String(format: "WSJT-X %.3f %@", st.frequencyMHz, st.mode))
                                        .appFont(.caption2, design: .monospaced)
                                        .foregroundStyle(.green)
                                        .lineLimit(1)
                                } else {
                                    Text("WSJT-X :\(store.wsjtxService.listeningPort)")
                                        .appFont(.caption2, design: .monospaced)
                                        .foregroundStyle(.green)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.top, 1)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
        } detail: {
            VStack(spacing: 0) {
                if let report = store.integrityReport, report.hasIssues {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(report.summaryText)
                            .appFont(.caption, weight: .bold)
                            .lineLimit(1)
                        Spacer()
                        Button("自局設定で確認・バックアップ") {
                            store.selectedSection = .settings
                        }
                        .controlSize(.mini)
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.16))
                    Divider()
                }
                if store.stationProfile.myCallsign.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && store.selectedSection != .settings {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.blue)
                        Text("自局コールサインが未設定です。最初に「自局設定」を登録するとログ入力・QSLカードに自動反映されます。")
                            .appFont(.caption)
                            .lineLimit(1)
                        Spacer()
                        Button("自局設定を開く") {
                            store.selectedSection = .settings
                        }
                        .controlSize(.mini)
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.12))
                    Divider()
                }
                Group {
                    switch store.selectedSection {
                    case .qsoEntry:
                        QSOEntryView(store: store)
                    case .logbook:
                        LogbookView(store: store)
                    case .analytics:
                        AnalyticsAwardsView(store: store)
                    case .qslStudio:
                        QSLCardStudioView(store: store)
                    case .electronicQSL:
                        ElectronicQSLView(store: store)
                    case .importExport:
                        ImportMergeExportView(store: store)
                    case .utilities:
                        UtilityToolsView(store: store)
                    case .settings:
                        StationSettingsView(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    ControlGroup {
                        Button {
                            store.decreaseUITextSize()
                        } label: {
                            Label("文字を小さく", systemImage: "textformat.size.smaller")
                        }
                        .disabled(!store.uiTextSize.canDecrease)
                        .help("文字を小さくする（現在: \(store.uiTextSize.displayName)） [⌘-]")

                        Button {
                            store.increaseUITextSize()
                        } label: {
                            Label("文字を大きく", systemImage: "textformat.size.larger")
                        }
                        .disabled(!store.uiTextSize.canIncrease)
                        .help("文字を大きくする（現在: \(store.uiTextSize.displayName)） [⌘+]")
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if let message = store.statusMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(message)
                            .appFont(.callout)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(radius: 4, y: 2)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay {
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.down.fill")
                                    .appFont(.largeTitle)
                                    .foregroundStyle(Color.accentColor)
                                Text("ADIFファイル (.adi / .adif) をドロップしてインポート")
                                    .appFont(.headline)
                            }
                        }
                        .padding(16)
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.statusMessage)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                let ext = url.pathExtension.lowercased()
                if ext == "adi" || ext == "adif" {
                    Task { @MainActor in
                        store.handleDroppedADIF(url: url)
                    }
                }
            }
            return true
        }
        .appTextScaling(store.uiTextSize)
        .sheet(isPresented: $store.isPresentingNewQSO) {
            QSOEditorSheet(
                qso: store.newQSODraft(),
                isNew: true,
                timezone: store.stationProfile.displayTimezone
            ) { saved in
                store.upsertQSO(saved)
                store.showStatus("\(saved.callsign) との交信を記録しました。")
            }
            .appTextScaling(store.uiTextSize)
        }
        .sheet(item: $store.editingQSO) { item in
            QSOEditorSheet(
                qso: item,
                isNew: false,
                timezone: store.stationProfile.displayTimezone
            ) { saved in
                store.upsertQSO(saved)
                store.showStatus("\(saved.callsign) の交信を更新しました。")
            }
            .appTextScaling(store.uiTextSize)
        }
        .alert("エラー", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK") { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private func badge(for section: AppSection) -> some View {
        switch section {
        case .qsoEntry:
            EmptyView()
        case .logbook:
            if !store.qsos.isEmpty {
                Text("\(store.qsos.count)")
                    .appFont(.caption2, monospacedDigit: true)
                    .foregroundStyle(.secondary)
            }
        case .qslStudio:
            let queued = store.paperQueuedCount
            if queued > 0 {
                Text("\(queued)")
                    .appFont(.caption2, monospacedDigit: true)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.orange.opacity(0.2), in: Capsule())
                    .foregroundStyle(.orange)
            }
        case .electronicQSL:
            let queued = store.eqslQueuedCount
            if queued > 0 {
                Text("\(queued)")
                    .appFont(.caption2, monospacedDigit: true)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.blue.opacity(0.2), in: Capsule())
                    .foregroundStyle(.blue)
            }
        default:
            EmptyView()
        }
    }
}
