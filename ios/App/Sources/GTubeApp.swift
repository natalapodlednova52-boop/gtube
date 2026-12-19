import SwiftUI

@main
struct GTubeApp: App {
    @StateObject private var model: AppModel
    @StateObject private var bookmarks: BookmarkStore
    @StateObject private var browser: BrowserController

    init() {
        let appModel = AppModel()
        let store = BookmarkStore()
        _model = StateObject(wrappedValue: appModel)
        _bookmarks = StateObject(wrappedValue: store)
        _browser = StateObject(wrappedValue: BrowserController(model: appModel))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(bookmarks)
                .environmentObject(browser)
                .tint(model.paletteID.swatchColor)
        }
    }
}
