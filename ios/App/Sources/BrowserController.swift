import Foundation
import SwiftUI
import WebKit
import UIKit
import AVFAudio
import Combine
import Network

// MARK: - Вкладки нижнего дока

enum DockDestination: String, CaseIterable, Identifiable {
    case home
    case shorts
    case subscriptions
    case library
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .shorts: return "Shorts"
        case .subscriptions: return "Подписки"
        case .library: return "Библиотека"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .shorts: return "play.rectangle.on.rectangle.fill"
        case .subscriptions: return "rectangle.stack.fill"
        case .library: return "books.vertical.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var urlString: String? {
        switch self {
        case .home: return "https://m.youtube.com/"
        case .shorts: return "https://m.youtube.com/feed/shorts"
        case .subscriptions: return "https://m.youtube.com/feed/subscriptions"
        case .library: return "https://m.youtube.com/feed/library"
        case .settings: return nil
        }
    }
}

// MARK: - Контроллер браузера

final class BrowserController: NSObject, ObservableObject {
    weak var model: AppModel?
    let webView: WKWebView

    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var progress: Double = 0
    @Published var pageTitle = "gtube"
    @Published var currentURL: URL?
    @Published var isFullscreen = false
    @Published var isConnected = true
    @Published var toast: String?
    @Published var sleepRemaining: Int?
    @Published var sleepTotalMinutes: Int?
    @Published var currentVideoID: String?

    let homeURL = URL(string: "https://m.youtube.com/")!

    private var observations: [NSKeyValueObservation] = []
    private var cancellables = Set<AnyCancellable>()
    private var toastWork: DispatchWorkItem?
    private var sleepTicker: AnyCancellable?
    private var lastScheme: ColorScheme = .light
    private var cssSource = ""
    private var jsSource = ""
    private var didStart = false
    private let pathMonitor = NWPathMonitor()

    init(model: AppModel) {
        self.model = model
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.websiteDataStore = .default()
        self.webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        loadResources()
        configureWebView()
        configureObserver()
        observeModel()
    }

    deinit {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "gtube")
        pathMonitor.cancel()
        observations.forEach { $0.invalidate() }
        cancellables.forEach { $0.cancel() }
    }

    // MARK: Ресурсы

    private func loadResources() {
        if let cssURL = Bundle.main.url(forResource: "gtube", withExtension: "css"),
           let css = try? String(contentsOf: cssURL, encoding: .utf8) {
            cssSource = css
        }
        if let jsURL = Bundle.main.url(forResource: "gtube", withExtension: "js"),
           let js = try? String(contentsOf: jsURL, encoding: .utf8) {
            jsSource = js
        }
    }

    private func configureWebView() {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Mobile/15E148 Safari/604.1"

        let controller = webView.configuration.userContentController
        controller.add(self, name: "gtube")
        let script = buildBootstrapScript()
        controller.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
    }

    private func configureObserver() {
        observations.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async { self?.canGoBack = view.canGoBack }
        })
        observations.append(webView.observe(\.canGoForward, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async { self?.canGoForward = view.canGoForward }
        })
        observations.append(webView.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async { self?.isLoading = view.isLoading }
        })
        observations.append(webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async { self?.progress = view.estimatedProgress }
        })
        observations.append(webView.observe(\.url, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async {
                self?.currentURL = view.url
                self?.refreshVideoState()
            }
        })
        observations.append(webView.observe(\.title, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async {
                if let title = view.title, !title.isEmpty {
                    self?.pageTitle = title
                }
            }
        })
    }

    private func observeModel() {
        model?.revisionPublisher()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.applySettings(scheme: self.lastScheme)
            }
            .store(in: &cancellables)
    }

    // MARK: Запуск

    func start() {
        guard !didStart else { return }
        didStart = true
        startNetworkMonitor()
        configureAudioSession()
        applyInterfaceStyle()
        load(url: homeURL)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.allowAirPlay, .allowBluetoothA2DP])
        try? session.setActive(true)
    }

    private func startNetworkMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            DispatchQueue.main.async {
                self?.isConnected = connected
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "app.gtube.network"))
    }

    // MARK: Навигация

    func load(url: URL) {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        webView.load(request)
    }

    func load(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        load(url: url)
    }

    func openTab(_ destination: DockDestination) {
        guard let urlString = destination.urlString, let url = URL(string: urlString) else { return }
        load(url: url)
    }

    func search(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var components = URLComponents(string: "https://m.youtube.com/results")
        components?.queryItems = [URLQueryItem(name: "search_query", value: trimmed)]
        if let url = components?.url {
            load(url: url)
        }
    }

    func goBack() {
        if webView.canGoBack { webView.goBack() }
    }

    func goForward() {
        if webView.canGoForward { webView.goForward() }
    }

    func reload() {
        if webView.url != nil {
            webView.reload()
        } else {
            load(url: homeURL)
        }
    }

    func handleDeepLink(_ url: URL) {
        if !didStart {
            start()
        }
        if url.scheme?.lowercased() == "gtube" {
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            if let target = components?.queryItems?.first(where: { $0.name == "url" })?.value,
               let targetURL = URL(string: target) {
                load(url: targetURL)
                return
            }
            if let video = components?.queryItems?.first(where: { $0.name == "v" })?.value,
               let url = URL(string: "https://m.youtube.com/watch?v=\(video)") {
                load(url: url)
                return
            }
            load(url: homeURL)
            return
        }
        load(url: url)
    }

    // MARK: Видео

    private func refreshVideoState() {
        guard let url = webView.url ?? currentURL else { return }
        currentVideoID = Self.videoID(from: url)
        if let title = webView.title, !title.isEmpty {
            pageTitle = title
        }
    }

    static func videoID(from url: URL) -> String? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        if components.path == "/watch",
           let value = components.queryItems?.first(where: { $0.name == "v" })?.value,
           !value.isEmpty {
            return value
        }
        if components.path.hasPrefix("/shorts/") {
            let parts = components.path.components(separatedBy: "/").filter { !$0.isEmpty }
            if parts.count >= 2 {
                return parts[1]
            }
        }
        if components.host?.contains("youtu.be") == true {
            let value = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return value.isEmpty ? nil : value
        }
        return nil
    }

    var isVideoPage: Bool {
        currentVideoID != nil
    }

    var isShortsPage: Bool {
        (webView.url ?? currentURL)?.path.hasPrefix("/shorts/") ?? false
    }

    var cleanTitle: String {
        var text = pageTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in [" - YouTube", " - YouTube Shorts", " — YouTube", " - YouTube Music"] {
            if text.hasSuffix(suffix) {
                text = String(text.dropLast(suffix.count))
            }
        }
        return text.isEmpty ? "Видео YouTube" : text
    }

    var canonicalURLString: String {
        if let id = currentVideoID {
            if isShortsPage {
                return "https://m.youtube.com/shorts/\(id)"
            }
            return "https://m.youtube.com/watch?v=\(id)"
        }
        return (webView.url ?? currentURL ?? homeURL).absoluteString
    }

    var canonicalURL: URL? {
        URL(string: canonicalURLString)
    }

    var shareURL: URL {
        if let id = currentVideoID {
            return URL(string: "https://youtu.be/\(id)") ?? homeURL
        }
        return webView.url ?? currentURL ?? homeURL
    }

    func copyLink() {
        UIPasteboard.general.string = shareURL.absoluteString
        showToast("Ссылка скопирована")
    }

    // MARK: JS-мост

    private func jsString(_ value: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed),
           let result = String(data: data, encoding: .utf8) {
            return result
        }
        return "\"\""
    }

    private func settingsLiteral(scheme: ColorScheme) -> String {
        guard let model else { return "{}" }
        let payload = model.settingsPayload(scheme: scheme)
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
           let result = String(data: data, encoding: .utf8) {
            return result
        }
        return "{}"
    }

    private func buildBootstrapScript() -> String {
        let settings = settingsLiteral(scheme: .light)
        return """
        (function () {
          try {
            var style = document.getElementById('gtube-style');
            if (!style) {
              style = document.createElement('style');
              style.id = 'gtube-style';
              (document.head || document.documentElement).appendChild(style);
            }
            style.textContent = \(jsString(cssSource));
          } catch (e) {}
          try {
            \(jsSource)
          } catch (e) {}
          try { window.gtube && window.gtube.apply(\(settings)); } catch (e) {}
        })();
        """
    }

    func setScheme(_ scheme: ColorScheme) {
        lastScheme = scheme
        applySettings(scheme: scheme)
    }

    private func applyInterfaceStyle() {
        switch model?.themeMode ?? .system {
        case .system: webView.overrideUserInterfaceStyle = .unspecified
        case .light: webView.overrideUserInterfaceStyle = .light
        case .dark: webView.overrideUserInterfaceStyle = .dark
        }
    }

    func applySettings(scheme: ColorScheme) {
        lastScheme = scheme
        applyInterfaceStyle()
        let literal = settingsLiteral(scheme: scheme)
        let script = "try { window.gtube && window.gtube.apply(\(literal)); } catch (e) {}"
        webView.evaluateJavaScript(script, completionHandler: nil)
        let styleScript = """
        (function () {
          try {
            var style = document.getElementById('gtube-style');
            if (!style) {
              style = document.createElement('style');
              style.id = 'gtube-style';
              (document.head || document.documentElement).appendChild(style);
            }
            if (!style.textContent) { style.textContent = \(jsString(cssSource)); }
          } catch (e) {}
        })();
        """
        webView.evaluateJavaScript(styleScript, completionHandler: nil)
    }

    func setSpeed(_ rate: Double) {
        model?.playbackSpeed = rate
        let script = "try { window.gtube && window.gtube.setSpeed(\(rate)); } catch (e) {}"
        webView.evaluateJavaScript(script, completionHandler: nil)
        showToast(rate == 1.0 ? "Обычная скорость" : "Скорость \(Self.speedTitle(rate))")
    }

    static func speedTitle(_ rate: Double) -> String {
        let value = rate.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", rate)
            : String(format: "%.2f", rate).replacingOccurrences(of: "0$", with: "", options: .regularExpression)
        return "\(value)×"
    }

    func seekBy(_ seconds: Double) {
        let script = "try { window.gtube && window.gtube.seekBy(\(seconds)); } catch (e) {}"
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    // MARK: Таймер сна

    func startSleepTimer(minutes: Int) {
        cancelSleepTimer()
        sleepTotalMinutes = minutes
        sleepRemaining = minutes * 60
        sleepTicker = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, let remaining = self.sleepRemaining else { return }
                if remaining <= 1 {
                    self.sleepRemaining = nil
                    self.sleepTotalMinutes = nil
                    self.sleepTicker?.cancel()
                    self.sleepTicker = nil
                    self.webView.evaluateJavaScript("try { window.gtube && window.gtube.pause(); } catch (e) {}", completionHandler: nil)
                    self.showToast("Таймер сна: воспроизведение остановлено")
                } else {
                    self.sleepRemaining = remaining - 1
                }
            }
        showToast("Таймер сна: \(minutes) мин")
    }

    func cancelSleepTimer() {
        sleepTicker?.cancel()
        sleepTicker = nil
        sleepRemaining = nil
        sleepTotalMinutes = nil
    }

    static func formatRemaining(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", minutes, secs)
    }

    // MARK: Уведомления

    func showToast(_ text: String) {
        toastWork?.cancel()
        toast = text
        let work = DispatchWorkItem { [weak self] in
            self?.toast = nil
        }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }
}

// MARK: - WKScriptMessageHandler

extension BrowserController: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "fullscreen":
            if let value = body["value"] as? Bool {
                isFullscreen = value
            }
        case "route":
            if let urlString = body["url"] as? String, let url = URL(string: urlString) {
                currentURL = url
                currentVideoID = Self.videoID(from: url)
            }
            if let title = body["title"] as? String, !title.isEmpty {
                pageTitle = title
            }
        default:
            break
        }
    }
}

// MARK: - WKNavigationDelegate и WKUIDelegate

extension BrowserController: WKNavigationDelegate, WKUIDelegate {
    private static let allowedHosts: Set<String> = [
        "m.youtube.com", "www.youtube.com", "youtube.com", "youtu.be",
        "accounts.google.com", "accounts.youtube.com", "consent.youtube.com",
        "consent.google.com", "myaccount.google.com", "google.com", "www.google.com"
    ]

    private static func isAllowedHost(_ host: String) -> Bool {
        if allowedHosts.contains(host) { return true }
        let suffixes = [".youtube.com", ".youtube-nocookie.com", ".google.com", ".googleusercontent.com", ".gstatic.com", ".youtu.be"]
        return suffixes.contains { host.hasSuffix($0) }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""

        if scheme == "gtube" {
            handleDeepLink(url)
            decisionHandler(.cancel)
            return
        }

        if scheme == "youtube" || scheme == "vnd.youtube" {
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let video = components.queryItems?.first(where: { $0.name == "v" })?.value,
               !video.isEmpty,
               let target = URL(string: "https://m.youtube.com/watch?v=\(video)") {
                load(url: target)
            }
            decisionHandler(.cancel)
            return
        }

        if scheme == "http" || scheme == "https" {
            let host = (url.host ?? "").lowercased()
            if Self.isAllowedHost(host) || navigationAction.targetFrame?.isMainFrame == false {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                decisionHandler(.cancel)
            }
            return
        }

        decisionHandler(.cancel)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                let host = (url.host ?? "").lowercased()
                if Self.isAllowedHost(host) {
                    load(url: url)
                } else {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            } else {
                handleDeepLink(url)
            }
        }
        return nil
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        progress = 0
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        progress = max(progress, 0.5)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        progress = 1
        currentURL = webView.url
        refreshVideoState()
        applyInterfaceStyle()
        applySettings(scheme: lastScheme)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        showToast("Страница перезагружена")
        webView.reload()
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        if nsError.domain == NSURLErrorDomain &&
            (nsError.code == NSURLErrorNotConnectedToInternet || nsError.code == NSURLErrorNetworkConnectionLost) {
            showToast("Нет подключения к интернету")
            isConnected = false
        }
    }
}
