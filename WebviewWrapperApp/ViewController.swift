import UIKit
import WebKit

class ViewController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    var webView: WKWebView!
    private var topConstraint: NSLayoutConstraint!
    
    // Initial fallback colors matching Control D's Light (#F6F7F9) and Dark (#0D0E12) themes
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
        
        // Live observer that reports Control D's actual background color whenever the theme or page updates
        let observerJS = """
        (function() {
            function reportColor() {
                var candidates = [
                    document.querySelector('header'),
                    document.querySelector('nav'),
                    document.getElementById('root'),
                    document.getElementById('__next'),
                    document.body,
                    document.documentElement
                ];
                for (var i = 0; i < candidates.length; i++) {
                    var el = candidates[i];
                    if (!el) continue;
                    var bg = getComputedStyle(el).backgroundColor;
                    if (bg && bg !== 'rgba(0, 0, 0, 0)' && bg !== 'transparent') {
                        window.webkit.messageHandlers.themeColor.postMessage(bg);
                        return;
                    }
                }
            }
            window.addEventListener('load', reportColor);
            setTimeout(reportColor, 400);
            setTimeout(reportColor, 1200);
            var obs = new MutationObserver(reportColor);
            obs.observe(document.documentElement, { attributes: true, subtree: true, attributeFilter: ['class', 'style', 'data-theme'] });
        })();
        """
        let userScript = WKUserScript(source: observerJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        config.userContentController.addUserScript(userScript)
        config.userContentController.add(self, name: "themeColor")
        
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
        
        let url = URL(string: "https://controld.com/dashboard/statistics")!
        webView.load(URLRequest(url: url))
    }
    
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "themeColor", let colorStr = message.body as? String, let parsed = parseColor(colorStr) {
            DispatchQueue.main.async {
                self.applyTopColor(parsed)
            }
        }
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
    
    private func parseColor(_ str: String) -> UIColor? {
        let numbers = str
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
