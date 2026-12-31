//
//  MainNavigationController.swift
//  Todorim
//

import UIKit

/// iPad에서는 창 왼쪽 위에 시스템의 창 조절 버튼이 떠서 앱의 뒤로 가기 버튼과 제목을 가린다. 그만큼 화면을 아래로 내린다.
/// 조절 버튼이 없는 iPhone에서는 여백이 바뀌지 않는다.
class MainNavigationController: UINavigationController {
    
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        guard #available(iOS 26.0, *), let window = view.window else { return }
        
        let topWithControls = window.edgeInsets(for: .safeArea(cornerAdaptation: .vertical)).top
        let top = max(0, topWithControls - window.safeAreaInsets.top)
        if additionalSafeAreaInsets.top != top {
            additionalSafeAreaInsets.top = top
        }
    }
}
