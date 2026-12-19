import SwiftUI

// MARK: - Верхняя плавающая панель

struct TopBar: View {
    let colors: GTPaletteColors
    @ObservedObject var browser: BrowserController
    @Binding var activeDock: DockDestination
    let onSearch: () -> Void
    let onBookmarks: () -> Void
    let onSettings: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 8) {
            if browser.canGoBack {
                GlassCircleButton(icon: "chevron.left", label: "Назад", colors: colors) {
                    browser.goBack()
                }
            }
            HStack(spacing: 10) {
                GTLogo(colors: colors, size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("gtube")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(colors.onSurface)
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(colors.onSurfaceVariant)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Button(action: onSearch) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(colors.onSurface)
                        .frame(width: 36, height: 36)
                        .background(colors.surfaceContainerHigh.opacity(0.7), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(GTPressStyle())
                .accessibilityLabel("Поиск")

                Menu {
                    Button { onBookmarks() } label: {
                        Label("Мои закладки", systemImage: "bookmark.fill")
                    }
                    Button { browser.reload() } label: {
                        Label("Обновить", systemImage: "arrow.clockwise")
                    }
                    Button { browser.copyLink() } label: {
                        Label("Скопировать ссылку", systemImage: "link")
                    }
                    ShareLink(item: browser.shareURL) {
                        Label("Поделиться", systemImage: "square.and.arrow.up")
                    }
                    Divider()
                    Button { onSettings() } label: {
                        Label("Настройки", systemImage: "gearshape.fill")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(colors.onSurface)
                        .frame(width: 36, height: 36)
                        .background(colors.surfaceContainerHigh.opacity(0.7), in: Circle())
                        .contentShape(Circle())
                }
                .accessibilityLabel("Ещё")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .gtGlass(colors, scheme: scheme, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private var subtitle: String {
        if browser.isShortsPage { return "Shorts" }
        if browser.isVideoPage { return "Просмотр видео" }
        return activeDock.title
    }
}

// MARK: - Нижний док навигации

struct TabDock: View {
    let colors: GTPaletteColors
    @Binding var active: DockDestination
    let onSelect: (DockDestination) -> Void
    @Environment(\.colorScheme) private var scheme
    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(DockDestination.allCases) { item in
                let isSelected = item != .settings && active == item
                Button {
                    onSelect(item)
                } label: {
                    VStack(spacing: 3) {
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(colors.secondaryContainer)
                                    .frame(width: 52, height: 30)
                                    .matchedGeometryEffect(id: "dockPill", in: pillNamespace)
                            }
                            Image(systemName: item.icon)
                                .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? colors.onSecondaryContainer : colors.onSurfaceVariant)
                        }
                        .frame(height: 30)
                        Text(item.title)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? colors.onSurface : colors.onSurfaceVariant)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(GTPressStyle())
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .gtGlass(colors, scheme: scheme, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}

// MARK: - Быстрые действия над доком на странице видео

struct PlayerQuickBar: View {
    let colors: GTPaletteColors
    @ObservedObject var browser: BrowserController
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bookmarks: BookmarkStore
    @Environment(\.colorScheme) private var scheme
    let onOptions: () -> Void

    private var isBookmarked: Bool {
        bookmarks.contains(url: browser.canonicalURLString)
    }

    var body: some View {
        HStack(spacing: 6) {
            QuickBarButton(
                icon: isBookmarked ? "bookmark.fill" : "bookmark",
                title: isBookmarked ? "В закладках" : "В закладки",
                highlighted: isBookmarked,
                colors: colors,
                action: toggleBookmark
            )
            QuickBarButton(
                icon: "speedometer",
                title: "Скорость \(BrowserController.speedTitle(model.playbackSpeed))",
                highlighted: false,
                colors: colors,
                action: onOptions
            )
            if let remaining = browser.sleepRemaining {
                QuickBarButton(
                    icon: "moon.zzz.fill",
                    title: BrowserController.formatRemaining(remaining),
                    highlighted: true,
                    colors: colors,
                    action: { browser.cancelSleepTimer() }
                )
            }
        }
        .padding(6)
        .gtGlass(colors, scheme: scheme, in: Capsule())
    }

    private func toggleBookmark() {
        let added = bookmarks.toggle(
            title: browser.cleanTitle,
            url: browser.canonicalURLString,
            videoID: browser.currentVideoID
        )
        browser.showToast(added ? "Добавлено в закладки" : "Удалено из закладок")
    }
}

struct QuickBarButton: View {
    let icon: String
    let title: String
    let highlighted: Bool
    let colors: GTPaletteColors
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(highlighted ? colors.onSecondaryContainer : colors.onSurface)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(highlighted ? colors.secondaryContainer : Color.clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel(title)
    }
}
