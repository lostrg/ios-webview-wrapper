import UIKit
import WebKit

class ViewController: UIViewController, WKNavigationDelegate {
    var webView: WKWebView!
    private var topConstraint: NSLayoutConstraint!
    
    // Matches Control D's exact off-white (#F6F7F9) and dark charcoal (#0D0E12) backgrounds
    private let controlDBackground = UIColor { traitCollection in
        if traitCollection.userInterfaceStyle == .dark {
            return UIColor(red: 13/255, green: 14/255, blue: 18/255, alpha: 1.0)
        } else {
            return UIColor(red: 246/255, green: 247/255, blue: 249/255, alpha: 1.0)
        }
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        navigationController?.setNavigationBarHidden(true, animated: false)
        applyTopColor(controlDBackground)
        
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        
        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        
        webView.isOpaque = false
        webView.backgroundColor = controlDBackground
        webView.scrollView.backgroundColor = controlDBackground
        
        view.addSubview(webView)
        
        topConstraint = webView.topAnchor.constraint(equalTo: view.topAnchor, constant: 0)
        
        NSLayoutConstraint.activate([
            topConstraint,
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
            config.setValue(true, forKey: "allowUniversalAccessFromFileURLs")
        }
        
        let url = URL(string: "https://controld.com")!
        webView.load(URLRequest(url: url))
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        view.window?.backgroundColor = view.backgroundColor
    }
    
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        topConstraint.constant = view.safeAreaInsets.top
    }
    
    private func applyTopColor(_ color: UIColor) {
        view.backgroundColor = color
        view.window?.backgroundColor = color
        webView?.backgroundColor = color
        webView?.scrollView.backgroundColor = color
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Checks <meta name="theme-color">, <body>, and <html> while ignoring transparent rgba(..., 0)
        let js = """
        (function() {
            var meta = document.querySelector('meta[name="theme-color"]');
            if (meta && meta.content) return meta.content;
            var bodyBg = getComputedStyle(document.body).backgroundColor;
            if (bodyBg && bodyBg !== 'rgba(0, 0, 0, 0)' && bodyBg !== 'transparent') return bodyBg;
            var htmlBg = getComputedStyle(document.documentElement).backgroundColor;
            if (htmlBg && htmlBg !== 'rgba(0, 0, 0, 0)' && htmlBg !== 'transparent') return htmlBg;
            return '';
        })();
        """
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            guard let colorStr = result as? String, !colorStr.isEmpty else { return }
            if let parsedColor = self?.parseColor(colorStr) {
                DispatchQueue.main.async {
                    self?.applyTopColor(parsedColor)
                }
            }
        }
    }
    
    private func parseColor(_ str: String) -> UIColor? {
        let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("#") {
            var hex = String(trimmed.dropFirst())
            if hex.count == 3 {
                hex = hex.map { "\($0)\($0)" }.joined()
            }
            guard hex.count == 6, let intVal = Int(hex, radix: 16) else { return nil }
            return UIColor(
                red: CGFloat((intVal >> 16) & 0xFF) / 255.0,
                green: CGFloat((intVal >> 8) & 0xFF) / 255.0,
                blue: CGFloat(intVal & 0xFF) / 255.0,
                alpha: 1.0
            )
        }
        let numbers = trimmed
            .replacingOccurrences(of: "rgba(", with: "")
            .replacingOccurrences(of: "rgb(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .split(separator: ",")
            .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard numbers.count >= 3 else { return nil }
        if numbers.count >= 4 && numbers[3] == 0 { return nil }
        return UIColor(red: numbers[0]/255.0, green: numbers[1]/255.0, blue: numbers[2]/255.0, alpha: 1.0)
    }
    
    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let trust = challenge.protectionSpace.serverTrust
        
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
            if let trust = trust {
                let exceptions = SecTrustCopyExceptions(trust)
                SecTrustSetExceptions(trust, exceptions)
                completionHandler(.useCredential, URLCredential(trust: trust))
                return
            }
        }
        completionHandler(.performDefaultHandling, nil)
    }
}
