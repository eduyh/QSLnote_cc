import SwiftUI
import UniformTypeIdentifiers
import QSLnoteCore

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
            .navigationSplitViewColumnWidth(min: 200, ideal: 225, max: 260)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    SidebarGeoPathView(store: store)
                    VStack(alignment: .leading, spacing: 4) {
                        Divider()
                        HStack {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                                .foregroundStyle(.secondary)
                            Text(store.stationProfile.myCallsign.isEmpty ? "自局未設定" : store.stationProfile.myCallsign)
                                .font(.system(.caption, design: .monospaced).bold())
                            Spacer()
                            Text(store.stationProfile.displayTimezone.shortLabel)
                                .font(.caption2)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                        }
                        Text("\(store.qsos.count) QSO / \(store.uniqueCallsignCount) 局")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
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
                            .font(.caption.bold())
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
                            .font(.caption)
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
            .overlay(alignment: .bottom) {
                if let message = store.statusMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(message)
                            .font(.callout)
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
                                    .font(.largeTitle)
                                    .foregroundStyle(Color.accentColor)
                                Text("ADIFファイル (.adi / .adif) をドロップしてインポート")
                                    .font(.headline)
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
        .sheet(isPresented: $store.isPresentingNewQSO) {
            QSOEditorSheet(
                qso: store.newQSODraft(),
                isNew: true,
                timezone: store.stationProfile.displayTimezone
            ) { saved in
                store.upsertQSO(saved)
                store.showStatus("\(saved.callsign) との交信を記録しました。")
            }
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
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        case .qslStudio:
            let queued = store.paperQueuedCount
            if queued > 0 {
                Text("\(queued)")
                    .font(.caption2.monospacedDigit())
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.orange.opacity(0.2), in: Capsule())
                    .foregroundStyle(.orange)
            }
        case .electronicQSL:
            let queued = store.eqslQueuedCount
            if queued > 0 {
                Text("\(queued)")
                    .font(.caption2.monospacedDigit())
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
