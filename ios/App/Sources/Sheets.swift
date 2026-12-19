import SwiftUI

// MARK: - Настройки

struct SettingsSheet: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    private var colors: GTPaletteColors { model.paletteID.colors(scheme) }

    private static let speeds: [Double] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
    private static let sleepOptions: [Int] = [0, 15, 30, 45, 60]

    var body: some View {
        ZStack {
            colors.surface.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SheetHeader(
                        title: "Настройки gtube",
                        subtitle: "Material Design 3 · Liquid Glass",
                        colors: colors,
                        onClose: { dismiss() }
                    )
                    appearanceCard
                    playbackCard
                    libraryCard
                    aboutCard
                    resetButton
                    Text("gtube \(appVersion) · сборка \(buildNumber)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(colors.onSurfaceVariant)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 8)
                }
                .padding(16)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(colors.surface)
    }

    // MARK: Оформление

    private var appearanceCard: some View {
        M3Card(colors: colors) {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(icon: "paintpalette.fill", title: "Оформление", colors: colors)
                fieldLabel("Тема")
                M3SegmentedControl(
                    options: ThemeMode.allCases,
                    title: { $0.title },
                    selection: $model.themeMode,
                    colors: colors
                )
                fieldLabel("Палитра")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(GTPaletteID.allCases) { id in
                            M3Chip(
                                title: id.title,
                                selected: model.paletteID == id,
                                dot: id.swatchColor,
                                colors: colors
                            ) {
                                model.paletteID = id
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                Divider().overlay(colors.outlineVariant.opacity(0.5))
                settingToggle(
                    title: "Material Design 3 на сайте",
                    subtitle: "Скругления, карточки и приглушённые поверхности m.youtube.com в цветах выбранной палитры.",
                    isOn: $model.materialTheme
                )
                settingToggle(
                    title: "Ретро-детали 2021",
                    subtitle: "Классическая красная прямоугольная кнопка «Подписаться» и старые акценты.",
                    isOn: $model.retro2021
                )
                settingToggle(
                    title: "Скрывать полки Shorts",
                    subtitle: "Убирает подборки Shorts из ленты и рекомендаций.",
                    isOn: $model.hideShorts
                )
                settingToggle(
                    title: "Режим фокуса",
                    subtitle: "Прячет комментарии и похожие видео — ничего не отвлекает от просмотра.",
                    isOn: $model.focusMode
                )
                settingToggle(
                    title: "Компактная лента",
                    subtitle: "Меньше баннеров и лишних отступов.",
                    isOn: $model.compactMode
                )
            }
        }
    }

    // MARK: Воспроизведение

    private var playbackCard: some View {
        M3Card(colors: colors) {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(icon: "play.fill", title: "Воспроизведение", colors: colors)
                fieldLabel("Скорость")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.speeds, id: \.self) { rate in
                            M3Chip(
                                title: BrowserController.speedTitle(rate),
                                selected: abs(model.playbackSpeed - rate) < 0.001,
                                colors: colors
                            ) {
                                browser.setSpeed(rate)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                fieldLabel("Таймер сна")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.sleepOptions, id: \.self) { minutes in
                            M3Chip(
                                title: minutes == 0 ? "Выкл" : "\(minutes) мин",
                                selected: isSleepSelected(minutes),
                                colors: colors
                            ) {
                                selectSleep(minutes)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                if let remaining = browser.sleepRemaining {
                    HStack(spacing: 8) {
                        Image(systemName: "moon.zzz.fill")
                            .foregroundStyle(colors.primary)
                        Text("Остановится через \(BrowserController.formatRemaining(remaining))")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colors.onSurface)
                        Spacer(minLength: 4)
                        Button("Отменить") {
                            browser.cancelSleepTimer()
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.primary)
                    }
                    .padding(10)
                    .background(colors.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    // MARK: Библиотека

    private var libraryCard: some View {
        M3Card(colors: colors) {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(icon: "bookmark.fill", title: "Библиотека и данные", colors: colors)
                HStack(spacing: 12) {
                    M3IconBadge(icon: "bookmark.fill", colors: colors)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Мои закладки")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(colors.onSurface)
                        Text("Сохраняются в gtube локально: \(bookmarks.items.count)")
                            .font(.system(size: 12))
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                    Spacer(minLength: 0)
                }
                actionRow(icon: "clock.fill", title: "Очистить историю поиска", subtitle: "\(model.recentSearches.count) недавних запросов") {
                    model.clearRecentSearches()
                }
                actionRow(icon: "trash", title: "Очистить закладки", subtitle: "Удалить все сохранённые видео") {
                    bookmarks.clear()
                }
            }
        }
    }

    // MARK: О приложении

    private var aboutCard: some View {
        M3Card(colors: colors) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    GTLogo(colors: colors, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("gtube")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(colors.onSurface)
                        Text("Версия \(appVersion) · сборка \(buildNumber)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                    Spacer(minLength: 0)
                }
                Text("Современный клиент-оболочка для YouTube: Material Design 3, официальный Liquid Glass iOS 26 и лёгкие ретро-детали 2021 года. Видео, аккаунт и подписки работают через m.youtube.com.")
                    .font(.system(size: 13))
                    .foregroundStyle(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                Text("gtube не связан с Google или YouTube. «YouTube» — товарный знак Google LLC.")
                    .font(.system(size: 11))
                    .foregroundStyle(colors.onSurfaceVariant.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    featureBadge("Material 3")
                    featureBadge("Liquid Glass")
                    featureBadge("Retro 2021")
                }
            }
        }
    }

    private var resetButton: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) {
                model.resetAll()
                browser.cancelSleepTimer()
                browser.setSpeed(1.0)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 14, weight: .semibold))
                Text("Сбросить настройки")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(colors.error)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(colors.error.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(colors.error.opacity(0.25), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(GTPressStyle())
        .accessibilityLabel("Сбросить настройки")
    }

    // MARK: Вспомогательные элементы

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(colors.onSurfaceVariant)
    }

    private func settingToggle(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: isOn) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(colors.onSurface)
            }
            .toggleStyle(M3ToggleStyle(colors: colors))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(colors.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func actionRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                M3IconBadge(icon: icon, colors: colors)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(colors.onSurface)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(colors.onSurfaceVariant)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(GTPressStyle())
    }

    private func featureBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(colors.onSecondaryContainer)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(colors.secondaryContainer, in: Capsule())
    }

    private func isSleepSelected(_ minutes: Int) -> Bool {
        if minutes == 0 { return browser.sleepRemaining == nil }
        return browser.sleepTotalMinutes == minutes
    }

    private func selectSleep(_ minutes: Int) {
        if minutes == 0 {
            browser.cancelSleepTimer()
        } else {
            browser.startSleepTimer(minutes: minutes)
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
}

// MARK: - Настройки плеера (шторка для страницы видео)

struct PlayerOptionsSheet: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    private var colors: GTPaletteColors { model.paletteID.colors(scheme) }
    private static let speeds: [Double] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
    private static let sleepOptions: [Int] = [0, 15, 30, 45, 60]

    private var isBookmarked: Bool {
        bookmarks.contains(url: browser.canonicalURLString)
    }

    var body: some View {
        ZStack {
            colors.surface.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SheetHeader(
                        title: "Плеер",
                        subtitle: browser.cleanTitle,
                        colors: colors,
                        onClose: { dismiss() }
                    )
                    M3Card(colors: colors) {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(icon: "speedometer", title: "Скорость", colors: colors)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Self.speeds, id: \.self) { rate in
                                        M3Chip(
                                            title: BrowserController.speedTitle(rate),
                                            selected: abs(model.playbackSpeed - rate) < 0.001,
                                            colors: colors
                                        ) {
                                            browser.setSpeed(rate)
                                        }
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                    M3Card(colors: colors) {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(icon: "moon.zzz.fill", title: "Таймер сна", colors: colors)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Self.sleepOptions, id: \.self) { minutes in
                                        M3Chip(
                                            title: minutes == 0 ? "Выкл" : "\(minutes) мин",
                                            selected: isSleepSelected(minutes),
                                            colors: colors
                                        ) {
                                            selectSleep(minutes)
                                        }
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            if let remaining = browser.sleepRemaining {
                                Text("Остановится через \(BrowserController.formatRemaining(remaining))")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(colors.primary)
                            }
                        }
                    }
                    M3Card(colors: colors) {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(icon: "bookmark.fill", title: "Видео", colors: colors)
                            HStack(spacing: 8) {
                                M3PillButton(
                                    title: isBookmarked ? "В закладках" : "В закладки",
                                    icon: isBookmarked ? "bookmark.fill" : "bookmark",
                                    colors: colors
                                ) {
                                    toggleBookmark()
                                }
                                ShareLink(item: browser.shareURL) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "square.and.arrow.up")
                                            .font(.system(size: 13, weight: .semibold))
                                        Text("Поделиться")
                                            .font(.system(size: 14, weight: .semibold))
                                    }
                                    .foregroundStyle(colors.primary)
                                    .padding(.horizontal, 16)
                                    .frame(height: 42)
                                    .overlay(Capsule().strokeBorder(colors.outlineVariant, lineWidth: 1))
                                    .contentShape(Capsule())
                                }
                            }
                            Button {
                                browser.copyLink()
                            } label: {
                                Label("Скопировать ссылку", systemImage: "link")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(colors.primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(colors.surface)
    }

    private func isSleepSelected(_ minutes: Int) -> Bool {
        if minutes == 0 { return browser.sleepRemaining == nil }
        return browser.sleepTotalMinutes == minutes
    }

    private func selectSleep(_ minutes: Int) {
        if minutes == 0 {
            browser.cancelSleepTimer()
        } else {
            browser.startSleepTimer(minutes: minutes)
        }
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

// MARK: - Закладки

struct BookmarksSheet: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bookmarks: BookmarkStore
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    private var colors: GTPaletteColors { model.paletteID.colors(scheme) }

    var body: some View {
        ZStack {
            colors.surface.ignoresSafeArea()
            VStack(spacing: 0) {
                SheetHeader(
                    title: "Мои закладки",
                    subtitle: "\(bookmarks.items.count) сохранено в gtube",
                    colors: colors,
                    onClose: { dismiss() }
                )
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)

                if bookmarks.items.isEmpty {
                    ContentUnavailableView {
                        Label("Пока пусто", systemImage: "bookmark")
                            .foregroundStyle(colors.onSurface)
                    } description: {
                        Text("Откройте видео и нажмите «В закладки» — оно сохранится здесь.")
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(bookmarks.items) { item in
                                bookmarkRow(item)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(colors.surface)
    }

    private func bookmarkRow(_ item: Bookmark) -> some View {
        HStack(spacing: 10) {
            Button {
                browser.load(urlString: item.url)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    M3IconBadge(
                        icon: item.isShorts ? "play.rectangle.on.rectangle.fill" : "play.fill",
                        colors: colors
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title.isEmpty ? "Видео YouTube" : item.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(colors.onSurface)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(item.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(colors.onSurfaceVariant)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(GTPressStyle())

            Button {
                bookmarks.remove(item)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(colors.error)
                    .frame(width: 38, height: 38)
                    .background(colors.error.opacity(0.08), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(GTPressStyle())
            .accessibilityLabel("Удалить закладку")
        }
        .padding(12)
        .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(colors.outlineVariant.opacity(0.35), lineWidth: 0.6)
        )
    }
}

// MARK: - Поиск

struct SearchOverlay: View {
    let colors: GTPaletteColors
    @ObservedObject var browser: BrowserController
    @EnvironmentObject private var model: AppModel
    @Binding var isPresented: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture { close() }

            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(colors.onSurfaceVariant)
                    TextField("Поиск на YouTube", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(colors.onSurface)
                        .submitLabel(.search)
                        .focused($focused)
                        .onSubmit { submit() }
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 17))
                                .foregroundStyle(colors.onSurfaceVariant)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Очистить")
                    }
                    Button("Найти") { submit() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(colors.primary)
                        .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .gtGlass(colors, scheme: scheme, in: RoundedRectangle(cornerRadius: 26, style: .continuous))

                if !model.recentSearches.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Недавние запросы")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(colors.onSurfaceVariant)
                            Spacer()
                            Button("Очистить") {
                                model.clearRecentSearches()
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colors.primary)
                            .buttonStyle(.plain)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(model.recentSearches, id: \.self) { recent in
                                    M3Chip(
                                        title: recent,
                                        selected: false,
                                        icon: "clock.fill",
                                        colors: colors
                                    ) {
                                        query = recent
                                        submit()
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .padding(16)
                    .background(colors.surfaceContainerLow, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(colors.outlineVariant.opacity(0.35), lineWidth: 0.6)
                    )
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .transition(.opacity)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                focused = true
            }
        }
    }

    private func submit() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.addRecentSearch(trimmed)
        browser.search(trimmed)
        isPresented = false
    }

    private func close() {
        isPresented = false
    }
}
