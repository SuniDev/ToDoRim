//
//  FAFlowLayout.swift
//  FAPaginationLayout
//
//  Created by Fahid Attique on 14/06/2017.
//  Copyright © 2017 Fahid Attique. All rights reserved.
//

import UIKit

public class FAPaginationLayout: UICollectionViewFlowLayout {
    
    //  Class properties
    
    var insertingTopCells: Bool = false
    var sizeForTopInsertions: CGSize = CGSize.zero

    //  Preparing the layout
    
    override public func prepare() {
        
        super.prepare()

        self.minimumLineSpacing = 30.0
        self.minimumInteritemSpacing = 30.0
        let oldSize: CGSize = sizeForTopInsertions
        
        if insertingTopCells {
            
            let newSize: CGSize  = collectionViewContentSize
            let xOffset: CGFloat = collectionView!.contentOffset.x + (newSize.width - oldSize.width)
            let newOffset: CGPoint = CGPoint(x: xOffset, y: collectionView!.contentOffset.y)
            collectionView!.contentOffset = newOffset
        } else {
            insertingTopCells = false
        }

        sizeForTopInsertions = collectionViewContentSize
    }
    
    //  목록 크기가 바뀌면 카드 크기도 delegate에 다시 묻는다. 이렇게 하지 않으면 창이 작아질 때 예전 크기로 남는다.
    
    override public func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        return newBounds.size != collectionView?.bounds.size || super.shouldInvalidateLayout(forBoundsChange: newBounds)
    }
    
    override public func invalidationContext(forBoundsChange newBounds: CGRect) -> UICollectionViewLayoutInvalidationContext {
        let context = super.invalidationContext(forBoundsChange: newBounds)
        if newBounds.size != collectionView?.bounds.size, let context = context as? UICollectionViewFlowLayoutInvalidationContext {
            // 폭만 바뀌었을 때는 둘 다 켜야 다시 묻는다.
            context.invalidateFlowLayoutDelegateMetrics = true
            context.invalidateFlowLayoutAttributes = true
        }
        return context
    }
    
    //  configuring the content offsets relative to the scroll velocity
    
    //  Solution provided by orlandoamorim

    var lastPoint: CGPoint = CGPoint.zero
    
    //  configuring the content offsets relative to the scroll velocity
    override public func targetContentOffset(forProposedContentOffset proposedContentOffset: CGPoint, withScrollingVelocity velocity: CGPoint) -> CGPoint {
        guard let layoutAttributes: Array = layoutAttributesForElements(in: collectionView?.bounds ?? .zero) else { return .zero }
        
        if layoutAttributes.count == 0 {
            return proposedContentOffset
        }
        var targetIndex = layoutAttributes.count / 2
        
        // Skip to the next cell, if there is residual scrolling velocity left.
        // This helps to prevent glitches
        let velocityX = velocity.x
        
        if velocityX > 0 {
            targetIndex += 1
        } else if velocityX < 0.0 {
            targetIndex -= 1
        } else if velocityX == 0 {
            return lastPoint
        }
        
        if targetIndex >= layoutAttributes.count {
            targetIndex = layoutAttributes.count - 1
        }
        
        if targetIndex < 0 {
            targetIndex = 0
        }
        
        let targetAttribute = layoutAttributes[targetIndex]
        
        lastPoint = CGPoint(x: targetAttribute.center.x - collectionView!.bounds.size.width * 0.5, y: proposedContentOffset.y)
        return lastPoint
    }
    
//    //  Solution provided by Evyasafmordechai
//
//    override public func targetContentOffset(forProposedContentOffset proposedContentOffset: CGPoint, withScrollingVelocity velocity: CGPoint) -> CGPoint {
//        var layoutAttributes: Array = layoutAttributesForElements(in: collectionView!.bounds)!
//
//        if layoutAttributes.count == 0 {
//            return proposedContentOffset
//        }
//        var targetIndex = layoutAttributes.count / 2
//
//        // Skip to the next cell, if there is residual scrolling velocity left.
//        // This helps to prevent glitches
//        let vX = velocity.x
//        if vX > 0 {
//            targetIndex += 1
//        } else if vX < 0 {
//            targetIndex -= 1
//        }
//
//        if targetIndex >= layoutAttributes.count {
//            targetIndex = layoutAttributes.count - 1
//        }
//        if targetIndex < 0 {
//            targetIndex = 0
//        }
//        let targetAttribute = layoutAttributes[targetIndex]
//        return CGPoint(x: targetAttribute.center.x - collectionView!.bounds.size.width * 0.5, y: proposedContentOffset.y)
//
//    }
    
    //  The below commented code contains a bug in scrolling and tapping while scrolling of cells

//    override public func targetContentOffset(forProposedContentOffset proposedContentOffset: CGPoint, withScrollingVelocity velocity: CGPoint) -> CGPoint {
//
//        var layoutAttributes: Array = layoutAttributesForElements(in: collectionView!.bounds)!
//
//        if layoutAttributes.count == 0 {
//            return proposedContentOffset
//        }
//
//        var firstAttribute: UICollectionViewLayoutAttributes = layoutAttributes[0]
//
//        for attribute: UICollectionViewLayoutAttributes in layoutAttributes {
//
//            if attribute.representedElementCategory != .cell {
//                continue
//            }
//
//            if((velocity.x > 0.0 && attribute.center.x > firstAttribute.center.x) ||
//                (velocity.x <= 0.0 && attribute.center.x < firstAttribute.center.x)) {
//                firstAttribute = attribute;
//            }
//        }
//
//        return CGPoint(x: firstAttribute.center.x - collectionView!.bounds.size.width * 0.5, y: proposedContentOffset.y)
//    }

}
