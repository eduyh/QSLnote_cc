import SwiftUI
import UIKit

@MainActor
enum IOSKeyboard {
    static func dismiss() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

extension View {
    func iosKeyboardDismissible() -> some View {
        self
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完了") {
                        IOSKeyboard.dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
    }
}
