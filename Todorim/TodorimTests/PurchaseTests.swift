//
//  PurchaseTests.swift
//  TodorimTests
//

import XCTest
import StoreKit
@testable import Todorim

final class PurchaseTests: XCTestCase {
    
    private final class FakeTransaction: SKPaymentTransaction {
        private let state: SKPaymentTransactionState
        private let fakePayment: SKMutablePayment
        
        init(_ state: SKPaymentTransactionState, productID: String = "com.adcapsule.ToDoRim.product") {
            self.state = state
            fakePayment = SKMutablePayment()
            fakePayment.productIdentifier = productID
            super.init()
        }
        
        override var transactionState: SKPaymentTransactionState { return state }
        override var payment: SKPayment { return fakePayment }
    }
    
    private final class FakeQueue: SKPaymentQueue {
        var finished: [SKPaymentTransaction] = []
        var fakeTransactions: [SKPaymentTransaction] = []
        override var transactions: [SKPaymentTransaction] { return fakeTransactions }
        override func finishTransaction(_ transaction: SKPaymentTransaction) { finished.append(transaction) }
    }
    
    private final class Delegate: PurchaseManagerDelegate {
        var events: [String] = []
        func purchaseDidUpdate() { }
        func purchaseDidComplete() { events.append("purchased") }
        func restoreDidComplete() { events.append("restored") }
        func restoreDidFindNothing() { events.append("nothing") }
        func restoreDidFail() { events.append("failed") }
        func restoreDidCancel() { events.append("cancelled") }
    }
    
    private var defaults: UserDefaultsRestorer!
    private let queue = FakeQueue()
    private let delegate = Delegate()
    private lazy var manager: PurchaseManager = {
        let manager = PurchaseManager(queue: queue)
        manager.delegate = delegate
        return manager
    }()
    
    override func setUp() {
        super.setUp()
        defaults = UserDefaultsRestorer(.isAdsRemoved)
    }
    
    override func tearDown() {
        defaults.restore()
        super.tearDown()
    }
    
    func testPurchase() {
        manager.paymentQueue(queue, updatedTransactions: [FakeTransaction(.purchasing)])
        XCTAssertFalse(Utils.isAdsRemoved)
        XCTAssertTrue(queue.finished.isEmpty)
        
        manager.paymentQueue(queue, updatedTransactions: [FakeTransaction(.purchased)])
        XCTAssertTrue(Utils.isAdsRemoved)
        XCTAssertEqual(queue.finished.count, 1)
        XCTAssertEqual(delegate.events, ["purchased"])
    }
    
    func testRestoreTellsUserOnce() {
        manager.paymentQueue(queue, updatedTransactions: [FakeTransaction(.restored), FakeTransaction(.restored)])
        manager.paymentQueueRestoreCompletedTransactionsFinished(queue)
        XCTAssertTrue(Utils.isAdsRemoved)
        XCTAssertEqual(queue.finished.count, 2)
        XCTAssertEqual(delegate.events, ["restored"])
    }
    
    func testRestoreFinishedBeforeTransactionsArrive() {
        queue.fakeTransactions = [FakeTransaction(.restored)]
        manager.paymentQueueRestoreCompletedTransactionsFinished(queue)
        XCTAssertEqual(delegate.events, ["restored"])
    }
    
    func testRestoreWithNothingToRestore() {
        manager.paymentQueue(queue, updatedTransactions: [FakeTransaction(.restored, productID: "other")])
        manager.paymentQueueRestoreCompletedTransactionsFinished(queue)
        XCTAssertFalse(Utils.isAdsRemoved)
        XCTAssertEqual(delegate.events, ["nothing"])
    }
    
    func testRestoreFailureAndCancel() {
        manager.paymentQueue(queue, restoreCompletedTransactionsFailedWithError: URLError(.notConnectedToInternet))
        manager.paymentQueue(queue, restoreCompletedTransactionsFailedWithError: SKError(.paymentCancelled))
        XCTAssertEqual(delegate.events, ["failed", "cancelled"])
    }
    
    /// 이미 광고를 제거한 사용자의 상태는 어떤 결과가 와도 되돌리지 않는다.
    func testNeverTurnsAdsBackOn() {
        UserDefaultStorage.set(true, forKey: .isAdsRemoved)
        manager.paymentQueue(queue, updatedTransactions: [FakeTransaction(.failed), FakeTransaction(.deferred)])
        manager.paymentQueue(queue, restoreCompletedTransactionsFailedWithError: SKError(.unknown))
        XCTAssertTrue(Utils.isAdsRemoved)
    }
}
