import SwiftUI
import QSLnoteCore
import QSLnoteShared

@main
struct QSLnoteiOSApp: App {
    @State private var store = IOSLogbookStore()

    var body: some Scene {
        WindowGroup {
            IOSRootTabView(store: store)
                .onOpenURL { url in
                    store.handleIncomingFileURL(url)
                }
        }
    }
}
