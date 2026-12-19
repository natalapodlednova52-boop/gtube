import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeDock: DockDestination = .home
    @State private var showSettings = false
    @State private var showBookmarks = false
    @State private var showPlayerOptions = false
    @State private var showSearch = false

    private var colors: GTPaletteColors { model.paletteID.colors(colorScheme) }

    var body: some View {
        GeometryReader { geo in
            let palette = colors
            ZStack {
                palette.surface.ignoresSafeArea()

                WebPlayerView(
                    browser: browser,
                    topInset: geo.safeAreaInsets.top + 66,
                    bottomInset: geo.safeAreaInsets.bottom + (browser.isVideoPage ? 146 : 94)
                )
                .ignoresSafeArea()

                if !browser.isConnected {
                    OfflineOverlay(colors: palette) {
                        browser.reload()
                    }
                }

                if !browser.isFullscreen {
                    chrome(colors: palette)
                }

                if browser.isLoading && !browser.isFullscreen {
                    VStack(spacing: 0) {
                        ProgressView(value: max(0.05, browser.progress))
                            .progressViewStyle(.linear)
                            .tint(palette.primary)
                            .frame(height: 3)
                            .padding(.horizontal, 18)
                        Spacer(minLength: 0)
                    }
                }

                if let toast = browser.toast {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        ToastView(text: toast, colors: palette)
                            .padding(.bottom, 108)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if showSearch {
                    SearchOverlay(colors: palette, browser: browser, isPresented: $showSearch)
                        .zIndex(10)
                }
            }
        }
        .background(colors.surface.ignoresSafeArea())
        .preferredColorScheme(model.themeMode.colorScheme)
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environmentObject(model)
                .environmentObject(bookmarks)
                .environmentObject(browser)
        }
        .sheet(isPresented: $showBookmarks) {
            BookmarksSheet()
                .environmentObject(model)
                .environmentObject(bookmarks)
                .environmentObject(browser)
        }
        .sheet(isPresented: $showPlayerOptions) {
            PlayerOptionsSheet()
                .environmentObject(model)
                .environmentObject(bookmarks)
                .environmentObject(browser)
        }
        .onAppear {
            browser.setScheme(colorScheme)
            browser.start()
        }
        .onChange(of: colorScheme) { _, newScheme in
            browser.setScheme(newScheme)
        }
        .onChange(of: browser.isConnected) { _, connected in
            if connected {
                browser.showToast("Соединение восстановлено")
            }
        }
        .onOpenURL { url in
            browser.handleDeepLink(url)
        }
        .sensoryFeedback(.selection, trigger: activeDock)
        .animation(.snappy(duration: 0.25), value: browser.toast)
        .animation(.snappy(duration: 0.25), value: browser.isFullscreen)
        .animation(.snappy(duration: 0.2), value: showSearch)
    }

    @ViewBuilder
    private func chrome(colors palette: GTPaletteColors) -> some View {
        VStack(spacing: 0) {
            TopBar(
                colors: palette,
                browser: browser,
                activeDock: $activeDock,
                onSearch: { showSearch = true },
                onBookmarks: { showBookmarks = true },
                onSettings: { showSettings = true }
            )
            .padding(.horizontal, 12)
            .padding(.top, 4)

            Spacer(minLength: 0)

            if browser.isVideoPage {
                PlayerQuickBar(colors: palette, browser: browser) {
                    showPlayerOptions = true
                }
                .padding(.bottom, 8)
            }

            TabDock(colors: palette, active: $activeDock, onSelect: handleDock)
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
        }
    }

    private func handleDock(_ destination: DockDestination) {
        if destination == .settings {
            showSettings = true
            return
        }
        withAnimation(.snappy(duration: 0.25)) {
            activeDock = destination
        }
        browser.openTab(destination)
    }
}
