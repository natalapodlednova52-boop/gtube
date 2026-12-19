import Foundation
import SwiftUI
import Combine

// MARK: - Настройки приложения

final class AppModel: ObservableObject {
    @Published var themeMode: ThemeMode {
        didSet { commit() }
    }
    @Published var paletteID: GTPaletteID {
        didSet { commit() }
    }
    @Published var materialTheme: Bool {
        didSet { commit() }
    }
    @Published var retro2021: Bool {
        didSet { commit() }
    }
    @Published var focusMode: Bool {
        didSet { commit() }
    }
    @Published var hideShorts: Bool {
        didSet { commit() }
    }
    @Published var compactMode: Bool {
        didSet { commit() }
    }
    @Published var playbackSpeed: Double {
        didSet { commit() }
    }
    @Published var recentSearches: [String] {
        didSet { persist() }
    }
    @Published private(set) var revision: Int = 0

    private let defaults = UserDefaults.standard

    private enum Key {
        static let theme = "gt.theme"
        static let palette = "gt.palette"
        static let material = "gt.material"
        static let retro = "gt.retro"
        static let focus = "gt.focus"
        static let hideShorts = "gt.hideShorts"
        static let compact = "gt.compact"
        static let speed = "gt.speed"
        static let recent = "gt.recentSearches"
    }

    init() {
        let d = UserDefaults.standard
        themeMode = ThemeMode(rawValue: d.string(forKey: Key.theme) ?? "") ?? .system
        paletteID = GTPaletteID(rawValue: d.string(forKey: Key.palette) ?? "") ?? .sage
        materialTheme = d.object(forKey: Key.material) != nil ? d.bool(forKey: Key.material) : true
        retro2021 = d.object(forKey: Key.retro) != nil ? d.bool(forKey: Key.retro) : true
        focusMode = d.bool(forKey: Key.focus)
        hideShorts = d.bool(forKey: Key.hideShorts)
        compactMode = d.bool(forKey: Key.compact)
        let storedSpeed = d.double(forKey: Key.speed)
        playbackSpeed = storedSpeed > 0 ? storedSpeed : 1.0
        recentSearches = d.stringArray(forKey: Key.recent) ?? []
    }

    private func commit() {
        persist()
        revision &+= 1
    }

    private func persist() {
        defaults.set(themeMode.rawValue, forKey: Key.theme)
        defaults.set(paletteID.rawValue, forKey: Key.palette)
        defaults.set(materialTheme, forKey: Key.material)
        defaults.set(retro2021, forKey: Key.retro)
        defaults.set(focusMode, forKey: Key.focus)
        defaults.set(hideShorts, forKey: Key.hideShorts)
        defaults.set(compactMode, forKey: Key.compact)
        defaults.set(playbackSpeed, forKey: Key.speed)
        defaults.set(recentSearches, forKey: Key.recent)
    }

    func revisionPublisher() -> AnyPublisher<Int, Never> {
        $revision.eraseToAnyPublisher()
    }

    func addRecentSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var next = recentSearches.filter { $0.caseInsensitiveCompare(trimmed) != .orderedSame }
        next.insert(trimmed, at: 0)
        recentSearches = Array(next.prefix(8))
    }

    func clearRecentSearches() {
        recentSearches = []
    }

    func resetAll() {
        themeMode = .system
        paletteID = .sage
        materialTheme = true
        retro2021 = true
        focusMode = false
        hideShorts = false
        compactMode = false
        playbackSpeed = 1.0
        recentSearches = []
    }

    func settingsPayload(scheme: ColorScheme) -> [String: Any] {
        let palette = paletteID.colors(scheme)
        return [
            "theme": themeMode.rawValue,
            "scheme": scheme == .dark ? "dark" : "light",
            "material": materialTheme,
            "retro": retro2021,
            "focus": focusMode,
            "hideShorts": hideShorts,
            "compact": compactMode,
            "speed": playbackSpeed,
            "palette": palette.hex
        ]
    }
}

// MARK: - Закладки

struct Bookmark: Codable, Identifiable, Hashable {
    let id: String
    var title: String
    let url: String
    let videoID: String?
    let addedAt: Date

    var isShorts: Bool {
        url.contains("/shorts/")
    }

    var subtitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return isShorts ? "Shorts · \(formatter.string(from: addedAt))" : "Видео · \(formatter.string(from: addedAt))"
    }
}

final class BookmarkStore: ObservableObject {
    @Published private(set) var items: [Bookmark] = []

    private let defaults = UserDefaults.standard
    private let storageKey = "gt.bookmarks"

    init() {
        load()
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([Bookmark].self, from: data) else {
            items = []
            return
        }
        items = decoded.sorted { $0.addedAt > $1.addedAt }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: storageKey)
        }
        objectWillChange.send()
    }

    func contains(url: String) -> Bool {
        items.contains(where: { $0.url == url })
    }

    @discardableResult
    func toggle(title: String, url: String, videoID: String?) -> Bool {
        if let index = items.firstIndex(where: { $0.url == url }) {
            items.remove(at: index)
            save()
            return false
        }
        let item = Bookmark(
            id: videoID ?? url,
            title: title,
            url: url,
            videoID: videoID,
            addedAt: Date()
        )
        items.insert(item, at: 0)
        save()
        return true
    }

    func add(title: String, url: String, videoID: String?) {
        guard !items.contains(where: { $0.url == url }) else { return }
        let item = Bookmark(
            id: videoID ?? url,
            title: title,
            url: url,
            videoID: videoID,
            addedAt: Date()
        )
        items.insert(item, at: 0)
        save()
    }

    func remove(_ item: Bookmark) {
        items.removeAll(where: { $0.id == item.id })
        save()
    }

    func clear() {
        items = []
        save()
    }
}
