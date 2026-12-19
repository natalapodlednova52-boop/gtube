import Foundation
import UIKit
import SwiftUI
import ObjectiveC

// MARK: - Точка входа (вызывается C-шимом MODShim.c)

@_cdecl("gtube_tweak_init")
public func gtube_tweak_init() {
    if Thread.isMainThread {
        GTubeRuntime.shared.start()
    } else {
        DispatchQueue.main.async {
            GTubeRuntime.shared.start()
        }
    }
}

// MARK: - Свайзлинг

private func gtSwizzle(_ cls: AnyClass, _ original: Selector, _ replacement: Selector) {
    guard let originalMethod = class_getInstanceMethod(cls, original),
          let replacementMethod = class_getInstanceMethod(cls, replacement) else {
        return
    }
    let originalIMP = method_getImplementation(originalMethod)
    let replacementIMP = method_getImplementation(replacementMethod)
    if class_addMethod(cls, original, replacementIMP, method_getTypeEncoding(replacementMethod)) {
        class_replaceMethod(cls, replacement, originalIMP, method_getTypeEncoding(originalMethod))
    } else {
        method_exchangeImplementations(originalMethod, replacementMethod)
    }
}

extension UIView {
    @objc dynamic func gt_didAddSubview(_ subview: UIView) {
        self.gt_didAddSubview(subview)
        GTubeRuntime.shared.scheduleApply()
    }
}

extension UIViewController {
    @objc dynamic func gt_viewDidAppear(_ animated: Bool) {
        self.gt_viewDidAppear(animated)
        GTubeRuntime.shared.scheduleApply()
    }
}

extension UIWindow {
    @objc dynamic func gt_makeKeyAndVisible() {
        self.gt_makeKeyAndVisible()
        GTubeRuntime.shared.attachOverlay(to: self)
        GTubeRuntime.shared.scheduleApply()
    }
}

// MARK: - Состояние ретро-кнопок

private var gtOriginalStateKey: UInt8 = 0

private enum GTRetroKind {
    case subscribe
    case subscribed
}

private final class GTOriginalState: NSObject {
    let cornerRadius: CGFloat
    let backgroundColor: UIColor?
    let clipsToBounds: Bool
    let labelColors: [(UILabel, UIColor?)]

    init(cornerRadius: CGFloat, backgroundColor: UIColor?, clipsToBounds: Bool, labelColors: [(UILabel, UIColor?)]) {
        self.cornerRadius = cornerRadius
        self.backgroundColor = backgroundColor
        self.clipsToBounds = clipsToBounds
        self.labelColors = labelColors
    }
}

// MARK: - Рантайм gtube

final class GTubeRuntime: NSObject {
    static let shared = GTubeRuntime()

    private let settings = GTSettingsStore.shared
    private var started = false
    private var applyWork: DispatchWorkItem?
    private var overlayController: UIHostingController<GTFloatingButton>?
    private weak var overlayWindow: UIWindow?
    private var overlayConstraints: [NSLayoutConstraint] = []
    private var settingsController: UIHostingController<GTSettingsView>?
    private var styledTargets = NSHashTable<UIView>.weakObjects()
    private var appearanceApplied = false

    private static let subscribeWords: Set<String> = [
        "подписаться", "subscribe", "suscribirse", "s'abonner", "abonnieren",
        "iscriversi", "inscrever-se", "登録", "구독", "订阅", "訂閱"
    ]

    private static let subscribedWords: Set<String> = [
        "вы подписаны", "подписан", "subscribed", "suscrito", "abonné", "abonniert",
        "iscritto", "inscrito", "登録済み", "구독중", "已订阅", "已訂閱",
        "отписаться", "unsubscribe"
    ]

    private override init() {
        super.init()
    }

    func start() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.start()
            }
            return
        }
        guard !started else { return }
        started = true

        gtSwizzle(UIView.self, #selector(UIView.didAddSubview(_:)), #selector(UIView.gt_didAddSubview(_:)))
        gtSwizzle(UIViewController.self, #selector(UIViewController.viewDidAppear(_:)), #selector(UIViewController.gt_viewDidAppear(_:)))
        gtSwizzle(UIWindow.self, #selector(UIWindow.makeKeyAndVisible), #selector(UIWindow.gt_makeKeyAndVisible))

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowNotification(_:)),
            name: UIWindow.didBecomeKeyNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowNotification(_:)),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        if let window = keyWindow() {
            attachOverlay(to: window)
        }
        scheduleApply()
    }

    @objc private func handleWindowNotification(_ note: Notification) {
        if let window = note.object as? UIWindow {
            attachOverlay(to: window)
        } else if let window = keyWindow() {
            attachOverlay(to: window)
        }
        scheduleApply()
    }

    private func windows() -> [UIWindow] {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap { $0.windows }
    }

    private func keyWindow() -> UIWindow? {
        let all = windows()
        return all.first(where: { $0.isKeyWindow }) ?? all.first
    }

    // MARK: Применение оформления

    func scheduleApply() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.scheduleApply()
            }
            return
        }
        applyWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.applyNow()
        }
        applyWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    func applyNow() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.applyNow()
            }
            return
        }
        let allWindows = windows()
        for window in allWindows {
            let dark = isDark(for: window)
            let palette = settings.paletteID.colors(dark: dark)
            window.overrideUserInterfaceStyle = settings.themeMode.uiStyle
            if settings.materialEnabled {
                window.tintColor = palette.uiPrimary
                applyAppearance(palette: palette)
            } else {
                window.tintColor = nil
                resetAppearanceIfNeeded()
            }
        }

        var active = Set<ObjectIdentifier>()
        if settings.retroEnabled {
            for window in allWindows {
                let dark = isDark(for: window)
                let palette = settings.paletteID.colors(dark: dark)
                styleRetro(in: window, palette: palette, dark: dark, active: &active)
            }
        }
        restoreInactive(active: active)

        if settings.glassEnabled {
            if let window = keyWindow() {
                attachOverlay(to: window)
            }
        } else {
            removeOverlay()
        }
        overlayController?.overrideUserInterfaceStyle = settings.themeMode.uiStyle
        settingsController?.overrideUserInterfaceStyle = settings.themeMode.uiStyle
    }

    private func isDark(for window: UIWindow) -> Bool {
        switch settings.themeMode {
        case .light:
            return false
        case .dark:
            return true
        case .system:
            let style = window.traitCollection.userInterfaceStyle
            return style == .dark
        }
    }

    // MARK: Внешний вид (Material 3 акценты)

    private func applyAppearance(palette: GTPalette) {
        appearanceApplied = true
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = palette.uiSurface
        nav.titleTextAttributes = [.foregroundColor: palette.uiOnSurface]
        nav.largeTitleTextAttributes = [.foregroundColor: palette.uiOnSurface]
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = nav
        bar.scrollEdgeAppearance = nav
        bar.compactAppearance = nav
        bar.tintColor = palette.uiPrimary

        let tab = UITabBar.appearance()
        tab.tintColor = palette.uiPrimary
        tab.unselectedItemTintColor = palette.uiOnSurface.withAlphaComponent(0.55)

        UISwitch.appearance().onTintColor = palette.uiPrimary
        UISlider.appearance().minimumTrackTintColor = palette.uiPrimary
    }

    private func resetAppearanceIfNeeded() {
        guard appearanceApplied else { return }
        appearanceApplied = false
        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = nav
        bar.scrollEdgeAppearance = nav
        bar.compactAppearance = nav
        bar.tintColor = nil
        UITabBar.appearance().tintColor = nil
        UITabBar.appearance().unselectedItemTintColor = nil
        UISwitch.appearance().onTintColor = nil
        UISlider.appearance().minimumTrackTintColor = nil
    }

    // MARK: Ретро-кнопка «Подписаться» (2021)

    private func normalize(_ raw: String?) -> String? {
        guard let raw = raw else { return nil }
        var s = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.replacingOccurrences(of: "\u{00a0}", with: " ")
        while s.contains("  ") {
            s = s.replacingOccurrences(of: "  ", with: " ")
        }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: "!•· "))
        return s.isEmpty ? nil : s
    }

    private func retroKind(for raw: String?) -> GTRetroKind? {
        guard let s = normalize(raw) else { return nil }
        if Self.subscribedWords.contains(s) { return .subscribed }
        if Self.subscribeWords.contains(s) { return .subscribe }
        return nil
    }

    private func styleRetro(in root: UIView, palette: GTPalette, dark: Bool, active: inout Set<ObjectIdentifier>) {
        var stack: [UIView] = [root]
        while let view = stack.popLast() {
            if view.isHidden { continue }
            var kind: GTRetroKind?
            if let button = view as? UIButton {
                kind = retroKind(for: button.currentTitle) ?? retroKind(for: button.title(for: .normal))
            }
            if kind == nil, let label = view as? UILabel {
                kind = retroKind(for: label.text)
            }
            if kind == nil {
                kind = retroKind(for: view.accessibilityLabel)
            }
            if let kind = kind, let target = findRetroTarget(from: view) {
                style(target, kind: kind, palette: palette, dark: dark)
                active.insert(ObjectIdentifier(target))
            }
            if !view.subviews.isEmpty {
                stack.append(contentsOf: view.subviews)
            }
        }
    }

    private func findRetroTarget(from view: UIView) -> UIView? {
        var candidate: UIView?
        var current: UIView? = view
        var depth = 0
        while let v = current, depth < 8 {
            if v.accessibilityIdentifier == "gtube.floating" {
                return nil
            }
            let name = NSStringFromClass(type(of: v)).lowercased()
            if v is UIControl || name.contains("button") {
                candidate = v
                break
            }
            if v.bounds.width >= 64 && v.bounds.width <= 420 && v.bounds.height >= 28 && v.bounds.height <= 90 {
                candidate = v
            }
            current = v.superview
            depth += 1
        }
        guard let target = candidate else { return nil }
        if target.bounds.width < 44 || target.bounds.height < 24 || target.bounds.height > 100 {
            return nil
        }
        let targetName = NSStringFromClass(type(of: target)).lowercased()
        if targetName.contains("hosting") {
            return nil
        }
        return target
    }

    private func allLabels(in root: UIView) -> [UILabel] {
        var result: [UILabel] = []
        var stack: [UIView] = [root]
        while let view = stack.popLast() {
            if let label = view as? UILabel {
                result.append(label)
            }
            if !view.subviews.isEmpty {
                stack.append(contentsOf: view.subviews)
            }
        }
        return result
    }

    private func style(_ target: UIView, kind: GTRetroKind, palette: GTPalette, dark: Bool) {
        if objc_getAssociatedObject(target, &gtOriginalStateKey) == nil {
            let labels = allLabels(in: target).map { ($0, $0.textColor) }
            let state = GTOriginalState(
                cornerRadius: target.layer.cornerRadius,
                backgroundColor: target.backgroundColor,
                clipsToBounds: target.clipsToBounds,
                labelColors: labels
            )
            objc_setAssociatedObject(target, &gtOriginalStateKey, state, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }

        target.layer.cornerRadius = 2
        target.layer.masksToBounds = true
        target.clipsToBounds = true

        let textColor: UIColor
        if kind == .subscribed {
            target.backgroundColor = dark ? UIColor(white: 1.0, alpha: 0.14) : UIColor(gtHex: "E5E5E5")
            textColor = dark ? UIColor(gtHex: "D0D0D0") : UIColor(gtHex: "606060")
        } else {
            target.backgroundColor = palette.uiRed
            textColor = .white
        }
        for label in allLabels(in: target) {
            label.textColor = textColor
        }
        styledTargets.add(target)
    }

    private func restore(_ target: UIView) {
        guard let state = objc_getAssociatedObject(target, &gtOriginalStateKey) as? GTOriginalState else { return }
        target.layer.cornerRadius = state.cornerRadius
        target.backgroundColor = state.backgroundColor
        target.clipsToBounds = state.clipsToBounds
        for item in state.labelColors {
            item.0.textColor = item.1
        }
        objc_setAssociatedObject(target, &gtOriginalStateKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    private func restoreInactive(active: Set<ObjectIdentifier>) {
        let current = styledTargets
        let next = NSHashTable<UIView>.weakObjects()
        for target in current.allObjects {
            let id = ObjectIdentifier(target)
            if active.contains(id) {
                next.add(target)
            } else {
                restore(target)
            }
        }
        styledTargets = next
    }

    // MARK: Плавающая кнопка

    func attachOverlay(to window: UIWindow) {
        guard settings.glassEnabled else {
            removeOverlay()
            return
        }
        guard window.bounds.width > 100 else { return }

        if overlayWindow !== window {
            removeOverlayView()
            overlayWindow = window
        }
        if overlayController == nil {
            let controller = UIHostingController(
                rootView: GTFloatingButton(onTap: { [weak self] in
                    self?.openSettings()
                })
            )
            controller.view.backgroundColor = .clear
            controller.view.isOpaque = false
            overlayController = controller
        }
        guard let view = overlayController?.view else { return }
        if view.superview !== window {
            view.translatesAutoresizingMaskIntoConstraints = false
            window.addSubview(view)
            let constraints = [
                view.widthAnchor.constraint(equalToConstant: 70),
                view.heightAnchor.constraint(equalToConstant: 70),
                view.trailingAnchor.constraint(equalTo: window.safeAreaLayoutGuide.trailingAnchor, constant: -10),
                view.bottomAnchor.constraint(equalTo: window.safeAreaLayoutGuide.bottomAnchor, constant: -92)
            ]
            NSLayoutConstraint.activate(constraints)
            overlayConstraints = constraints
        }
        overlayWindow?.bringSubviewToFront(view)
        overlayController?.overrideUserInterfaceStyle = settings.themeMode.uiStyle
    }

    private func removeOverlayView() {
        NSLayoutConstraint.deactivate(overlayConstraints)
        overlayConstraints = []
        overlayController?.view.removeFromSuperview()
    }

    private func removeOverlay() {
        removeOverlayView()
    }

    // MARK: Шторка настроек

    private func openSettings() {
        guard settingsController == nil else { return }
        guard let window = overlayWindow ?? keyWindow(), let rootVC = window.rootViewController else { return }
        var top = rootVC
        while let presented = top.presentedViewController {
            top = presented
        }
        let controller = UIHostingController(
            rootView: GTSettingsView(onClose: { [weak self] in
                self?.closeSettings()
            })
        )
        controller.modalPresentationStyle = .pageSheet
        controller.overrideUserInterfaceStyle = settings.themeMode.uiStyle
        if let sheet = controller.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
        settingsController = controller
        top.present(controller, animated: true)
    }

    private func closeSettings() {
        settingsController?.dismiss(animated: true) { [weak self] in
            self?.settingsController = nil
        }
    }
}
