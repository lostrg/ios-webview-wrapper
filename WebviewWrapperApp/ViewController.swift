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
        
        view.backgroundColor = controlDBackground
        
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        
        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        
        // Disables automatic top/bottom WKWebView padding bars completely
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        
        webView.isOpaque = false
        webView.backgroundColor = controlDBackground
        webView.scrollView.backgroundColor = controlDBackground
        
        view.addSubview(webView)
        
        topConstraint = webView.topAnchor.constraint(equalTo: view.topAnchor, constant: 0)
        
        // Pins bottom, left, and right flush to the screen edges with zero gap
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
    
    // Pushes the top edge down by the exact height of the iPhone Air's Dynamic Island
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        topConstraint.constant = view.safeAreaInsets.top
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Dynamically samples Control D's live page color for the Dynamic Island area
        let js = "getComputedStyle(document.body).backgroundColor"
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            guard let rgbString = result as? String else { return }
            if let parsedColor = self?.parseRGB(rgbString) {
                DispatchQueue.main.async {
                    self?.view.backgroundColor = parsedColor
                    self?.webView.backgroundColor = parsedColor
                    self?.webView.scrollView.backgroundColor = parsedColor
                }
            }
        }
    }
    
    private func parseRGB(_ rgb: String) -> UIColor? {
        let numbers = rgb
            .replacingOccurrences(of: "rgba(", with: "")
            .replacingOccurrences(of: "rgb(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .split(separator: ",")
            .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard numbers.count >= 3 else { return nil }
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
