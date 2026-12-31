//
//  InterstitialAdManager.swift
//  Todorim
//

import UIKit

import GoogleMobileAds

/// 저장을 마친 뒤 보여주는 전면 광고. 저장 5회마다 한 번 보여주고, 광고 제거를 구매한 사용자에게는 보여주지 않는다.
final class InterstitialAdManager: NSObject {
    
    private let adUnitID: String
    private var interstitial: GADInterstitialAd?
    private var completion: (() -> Void)?
    
    init(adUnitID: String) {
        self.adUnitID = adUnitID
    }
    
    /// 이번 저장이 광고를 보여줄 차례이면 미리 불러온다.
    func load() {
        guard Utils.checkShowAds() else { return }
        GADInterstitialAd.load(withAdUnitID: adUnitID, request: GADRequest()) { [weak self] gad, error in
            if let error {
                print("Failed to load interstitial ad: \(error)")
                return
            }
            self?.interstitial = gad
            gad?.fullScreenContentDelegate = self
        }
    }
    
    /// 광고를 보여주고 광고가 끝나면 completion을 한 번 호출한다. 보여줄 광고가 없으면 바로 호출한다.
    func show(from viewController: UIViewController, completion: @escaping () -> Void) {
        guard let interstitial, Utils.checkShowAds() else {
            print("Ad wasn't ready")
            completion()
            return
        }
        self.completion = completion
        AnalyticsManager.shared.logEvent(.VIEW_ADS)
        interstitial.present(fromRootViewController: viewController)
    }
    
    private func finish() {
        let completion = completion
        self.completion = nil
        completion?()
    }
}

// MARK: - GADFullScreenContentDelegate
extension InterstitialAdManager: GADFullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ gad: GADFullScreenPresentingAd) {
        print("Ad was dismissed.")
        finish()
    }
    
    // 광고를 띄우지 못했을 때도 저장은 이미 끝났으므로 마무리한다.
    func ad(_ gad: GADFullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("Ad failed to present: \(error)")
        finish()
    }
}
