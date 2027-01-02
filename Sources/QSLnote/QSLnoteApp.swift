import SwiftUI
import AppKit
import QSLnoteCore
import QSLnoteShared

/// Workaround for CommandLineTools-only macOS 27.2 SDK lacking `libSwiftUIMacros.dylib`:
/// referencing `SwiftUI.State<Value>` through a typealias uses the underlying property wrapper struct directly.
public typealias ViewState<Value> = SwiftUI.State<Value>

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct QSLnoteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let store = LogbookStore()

    var body: some Scene {
        WindowGroup("QSLnote") {
            MainView(store: store)
                .frame(minWidth: 1140, minHeight: 720)
        }
        .defaultSize(width: 1400, height: 820)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新規QSO入力") {
                    store.focusNewQSOEntry()
                }
                .keyboardShortcut("n", modifiers: .command)

                Divider()

                Button("ADIFインポート...") {
                    store.selectedSection = .importExport
                }
                .keyboardShortcut("i", modifiers: .command)

                Button("全ログをADIFエクスポート...") {
                    let name = "QSLnote_\(RadioHelpers.formatADIFDateUTC(Date())).adi"
                    _ = store.exportADIFWithSavePanel(records: store.qsos, profile: .standardFull, defaultFilename: name)
                }
                .keyboardShortcut("e", modifiers: .command)
            }

            CommandGroup(after: .toolbar) {
                Button("ログ入力へ移動") {
                    store.selectedSection = .qsoEntry
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("交信ログ一覧へ移動") {
                    store.selectedSection = .logbook
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("QSLカード作成・印刷へ移動") {
                    store.selectedSection = .qslStudio
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("電子QSL管理へ移動") {
                    store.selectedSection = .electronicQSL
                }
                .keyboardShortcut("4", modifiers: .command)

                Button("便利ツールへ移動") {
                    store.selectedSection = .utilities
                }
                .keyboardShortcut("5", modifiers: .command)

                Button("アワード・集計へ移動") {
                    store.selectedSection = .analytics
                }
                .keyboardShortcut("6", modifiers: .command)

                Divider()

                Button("文字を大きく") {
                    store.increaseUITextSize()
                }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(!store.uiTextSize.canIncrease)

                Button("文字を小さく") {
                    store.decreaseUITextSize()
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(!store.uiTextSize.canDecrease)

                Button("文字サイズを標準に戻す") {
                    store.resetUITextSize()
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(store.uiTextSize == .standard)
            }
        }
    }
}
