import SwiftUI
import QSLnoteCore
import QSLnoteShared

struct IOSRootTabView: View {
    @Bindable var store: IOSLogbookStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            IOSQSOEntryView(store: store)
                .tabItem {
                    Label(IOSAppTab.qsoEntry.title, systemImage: IOSAppTab.qsoEntry.systemImage)
                }
                .tag(IOSAppTab.qsoEntry)

            IOSLogbookView(store: store)
                .tabItem {
                    Label(IOSAppTab.logbook.title, systemImage: IOSAppTab.logbook.systemImage)
                }
                .tag(IOSAppTab.logbook)

            IOSImportExportView(store: store)
                .tabItem {
                    Label(IOSAppTab.importExport.title, systemImage: IOSAppTab.importExport.systemImage)
                }
                .tag(IOSAppTab.importExport)

            IOSUtilitiesView(store: store)
                .tabItem {
                    Label(IOSAppTab.utilities.title, systemImage: IOSAppTab.utilities.systemImage)
                }
                .tag(IOSAppTab.utilities)

            IOSSettingsView(store: store)
                .tabItem {
                    Label(IOSAppTab.settings.title, systemImage: IOSAppTab.settings.systemImage)
                }
                .tag(IOSAppTab.settings)
        }
        .appTextScaling(store.uiTextSize)
        .overlay(alignment: .bottom) {
            if let message = store.statusMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(message)
                        .appFont(.callout)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.regularMaterial, in: Capsule())
                .shadow(radius: 4, y: 2)
                .padding(.bottom, 64)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.statusMessage)
        .alert("エラー", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK") { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}
