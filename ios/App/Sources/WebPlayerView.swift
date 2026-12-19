import SwiftUI
import WebKit

struct WebPlayerView: UIViewRepresentable {
    @ObservedObject var browser: BrowserController
    let topInset: CGFloat
    let bottomInset: CGFloat

    func makeUIView(context: Context) -> WKWebView {
        let view = browser.webView
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.allowsBackForwardNavigationGestures = true
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let insets: UIEdgeInsets
        if browser.isFullscreen {
            insets = .zero
        } else {
            insets = UIEdgeInsets(top: topInset, left: 0, bottom: bottomInset, right: 0)
        }
        if uiView.scrollView.contentInset != insets {
            uiView.scrollView.contentInset = insets
            uiView.scrollView.verticalScrollIndicatorInsets = insets
        }
    }
}
