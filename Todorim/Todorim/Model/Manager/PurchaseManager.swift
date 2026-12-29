//
//  PurchaseManager.swift
//  Todorim
//

import StoreKit

protocol PurchaseManagerDelegate: AnyObject {
    /// 결제 상태가 바뀌었다(진행 중 포함).
    func purchaseDidUpdate()
    func purchaseDidComplete()
    func restoreDidComplete()
    func restoreDidFindNothing()
    func restoreDidFail()
    func restoreDidCancel()
}

/// 광고 제거 구매를 처리한다.
/// 결제 결과는 설정 화면이 닫힌 뒤나 다음 실행 때도 올 수 있어, 앱이 켜져 있는 동안 계속 받는다.
class PurchaseManager: NSObject {
    static let shared = PurchaseManager()
    
    weak var delegate: PurchaseManagerDelegate?
    
    private let queue: SKPaymentQueue
    private let removeAdsProductID: String
    
    init(queue: SKPaymentQueue = .default(), removeAdsProductID: String = Constants.appProductId) {
        self.queue = queue
        self.removeAdsProductID = removeAdsProductID
    }
    
    /// 앱을 켤 때 한 번 호출한다.
    func start() {
        queue.add(self)
    }
    
    func purchase(_ product: SKProduct) {
        queue.add(SKPayment(product: product))
    }
    
    func restore() {
        queue.restoreCompletedTransactions()
    }
    
    private func isRemoveAds(_ transaction: SKPaymentTransaction) -> Bool {
        return transaction.payment.productIdentifier == removeAdsProductID
    }
}

// MARK: - SKPaymentTransactionObserver
extension PurchaseManager: SKPaymentTransactionObserver {
    func paymentQueue(_ queue: SKPaymentQueue, updatedTransactions transactions: [SKPaymentTransaction]) {
        delegate?.purchaseDidUpdate()
        for transaction in transactions {
            switch transaction.transactionState {
            case .purchased:
                if isRemoveAds(transaction) {
                    UserDefaultStorage.set(true, forKey: .isAdsRemoved)
                    delegate?.purchaseDidComplete()
                }
                queue.finishTransaction(transaction)
            case .restored:
                // 안내는 복원이 모두 끝났을 때 한 번만 한다.
                if isRemoveAds(transaction) {
                    UserDefaultStorage.set(true, forKey: .isAdsRemoved)
                }
                queue.finishTransaction(transaction)
            case .failed:
                queue.finishTransaction(transaction)
            default:
                break
            }
        }
    }
    
    func paymentQueueRestoreCompletedTransactionsFinished(_ queue: SKPaymentQueue) {
        let isRestored = Utils.isAdsRemoved || queue.transactions.contains { $0.transactionState == .restored && isRemoveAds($0) }
        if isRestored {
            delegate?.restoreDidComplete()
        } else {
            delegate?.restoreDidFindNothing()
        }
    }
    
    func paymentQueue(_ queue: SKPaymentQueue, restoreCompletedTransactionsFailedWithError error: Error) {
        if (error as? SKError)?.code == .paymentCancelled {
            delegate?.restoreDidCancel()
        } else {
            delegate?.restoreDidFail()
        }
    }
}
