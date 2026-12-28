import SwiftUI
import WebKit

/// OpenCode sunucusunun web arayuzunu (kok sayfa) gomulu gosterir.
struct WebInterfaceView: View {
    let config: ServerConfig
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            WebViewContainer(config: config)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Web Arayüzü")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Bitti") { dismiss() }
                    }
                }
        }
        .preferredColorScheme(.dark)
    }
}

private struct WebViewContainer: UIViewRepresentable {
    let config: ServerConfig

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        webView.backgroundColor = .black
        load(webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    func load(_ webView: WKWebView) {
        var base = config.baseURL.trimmingCharacters(in: .whitespaces)
        if !base.hasPrefix("http://") && !base.hasPrefix("https://") { base = "http://" + base }
        while base.hasSuffix("/") { base.removeLast() }
        guard var comps = URLComponents(string: base) else { return }
        if !config.password.isEmpty {
            // Kimlik bilgisini adrese gom: sayfanin API cagrilari da ayni kimlikle gitsin
            comps.user = config.username
            comps.password = config.password
        }
        guard let url = comps.url else { return }
        webView.load(URLRequest(url: url))
    }

    func makeCoordinator() -> Coordinator { Coordinator(config: config) }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let config: ServerConfig
        init(config: ServerConfig) { self.config = config }

        func webView(
            _ webView: WKWebView,
            didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodHTTPBasic,
               !config.password.isEmpty {
                let credential = URLCredential(
                    user: config.username,
                    password: config.password,
                    persistence: .none
                )
                completionHandler(.useCredential, credential)
            } else if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
                      let trust = challenge.protectionSpace.serverTrust {
                completionHandler(.useCredential, URLCredential(trust: trust))
            } else {
                completionHandler(.performDefaultHandling, nil)
            }
        }
    }
}
