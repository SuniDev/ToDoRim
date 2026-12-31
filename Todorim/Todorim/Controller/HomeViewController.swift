//
//  HomeViewController.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import UIKit

import Hero

class HomeViewController: BaseViewController {
    
    // MARK: - Dependencies
    private var homeService: HomeService?
    
    // MARK: - Data
    var groups: [TodoGroup] = []
    var todos: [TodoItem] = []
    var currentGroupIndex = 0
    var currentColors: [CGColor] = []
    var gradientLayer: CAGradientLayer = CAGradientLayer()
    private var collectionViewSize: CGSize = .zero
    
    // MARK: - Outlet
    @IBOutlet weak var backgroundView: UIView!
    @IBOutlet weak var weakLabel: UILabel!
    @IBOutlet weak var dateLabel: UILabel!
    @IBOutlet weak var collectionView: UICollectionView!
    
    // MARK: - Action
    @IBAction private func tappedSettingButton(_ sender: Any) {
        guard let viewController = UIStoryboard(name: "Setting", bundle: nil).instantiateViewController(withIdentifier: "SettingViewController") as? SettingViewController else { return }
        
        navigationController?.hero.isEnabled = false
        
        viewController.modalPresentationStyle = .pageSheet
        performUIUpdatesOnMain {
            self.present(viewController, animated: true, completion: nil)
        }
    }
    
    // MARK: - 의존성 주입
    func inject(service: HomeService) {
        self.homeService = service
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        Utils.requestTrackingAuthorization { }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        AnalyticsManager.shared.logEvent(.VIEW_HOME)
        fetchDataAndUI()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.resize(to: view.bounds)
        scrollToCurrentCardIfResized()
    }
    
    // MARK: - Data 설정
    func fetchDataAndUI() {
        guard let homeService = homeService else { return }
        groups = homeService.fetchGroups()
        todos = homeService.fetchTodos()
        
        collectionView.reloadData()
        updateBackground()
    }
    
    // MARK: - UI 설정
    override func configureUI() {
        configureDateLabel()
        configureCollectionView()
        
        if let firstGroup = groups.first {
            configureBackground(colors: [firstGroup.startColor, firstGroup.endColor])
        } else {
            configureBackground(colors: GroupColor.getColors(index: 0))
        }
    }
    
    private func configureDateLabel() {
        let now = Date()
        let weekFormatter = DateFormatter()
        weekFormatter.locale = Locale(identifier: "ko_KR")
        weekFormatter.dateFormat = "\(now.week())"
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "M월 d일"
        performUIUpdatesOnMain {
            self.weakLabel.text = weekFormatter.string(from: now)
            self.dateLabel.text = dateFormatter.string(from: now)
        }
    }
    
    private func configureCollectionView() {
        collectionView.register(UINib(nibName: "GroupCollectionViewCell", bundle: nil), forCellWithReuseIdentifier: "GroupCollectionViewCell")
        collectionView.register(UINib(nibName: "AddGroupCollectionViewCell", bundle: nil), forCellWithReuseIdentifier: "AddGroupCollectionViewCell")
        collectionView.contentInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
        collectionView.decelerationRate = UIScrollView.DecelerationRate.fast
    }
    
    private func configureBackground(colors: [UIColor]) {
        gradientLayer = Utils.getVerticalLayer(frame: view.bounds, colors: colors)
        
        performUIUpdatesOnMain {
            self.backgroundView.layer.addSublayer(self.gradientLayer)
        }
    }
    
    /// iPad에서 창 크기를 바꾸거나 iPhone Duo를 접고 펼치면 카드 크기가 바뀌므로, 보던 카드로 돌아간다.
    private func scrollToCurrentCardIfResized() {
        let size = collectionView.bounds.size
        guard size != collectionViewSize else { return }
        collectionViewSize = size
        
        collectionView.layoutIfNeeded()
        let lastIndex = collectionView.numberOfItems(inSection: 0) - 1
        guard lastIndex >= 0 else { return }
        let indexPath = IndexPath(item: min(currentGroupIndex, lastIndex), section: 0)
        collectionView.scrollToItem(at: indexPath, at: .centeredHorizontally, animated: false)
        (collectionView.collectionViewLayout as? FAPaginationLayout)?.lastPoint = collectionView.contentOffset
    }
    
    private func updateBackground() {
        currentColors = []
        
        if currentGroupIndex < groups.count {
            let group = groups[currentGroupIndex]
            currentColors = [group.startColor.cgColor, group.endColor.cgColor]
        } else {
            currentColors = GroupColor.getColors(index: 0).map { $0.cgColor }
        }
        
        let colorAnimation = CABasicAnimation(keyPath: "colors")
        colorAnimation.duration = 0.1
        colorAnimation.toValue = currentColors
        colorAnimation.fillMode = .forwards
        colorAnimation.isRemovedOnCompletion = false
        colorAnimation.delegate = self
        gradientLayer.add(colorAnimation, forKey: "colorChange")
    }
}

// MARK: - Navigation
extension HomeViewController {
    private func popToSelf() {
        navigationController?.hero.isEnabled = true
        navigationController?.hero.navigationAnimationType = .none
        
        performUIUpdatesOnMain {
            self.navigationController?.popToViewController(self, animated: true)
        }
    }
    
    private func moveToAddGroup() {
        AnalyticsManager.shared.logEvent(.TAP_HOME_WRITE_GROUP)
        
        guard let groupRepository = homeService?.groupRepository, let todoRepository = homeService?.todoRepository else { return }
        let service = WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository)
        
        guard let viewController = UIStoryboard(name: "Group", bundle: nil).instantiateViewController(withIdentifier: "WriteGroupViewController") as? WriteGroupViewController else { return }
        
        viewController.inject(service: service)
        viewController.delegate = self
        viewController.view.hero.id = AppHeroId.viewGroup.getId()
        
        navigationController?.hero.isEnabled = true
        navigationController?.hero.navigationAnimationType = .none
        
        performUIUpdatesOnMain {
            self.navigationController?.pushViewController(viewController, animated: true)
        }
    }
    
    private func moveToGroupDetail(with group: TodoGroup) {
        guard let groupRepository = homeService?.groupRepository, let todoRepository = homeService?.todoRepository else { return }
        let service = GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository)
        
        guard let viewController = UIStoryboard(name: "Group", bundle: nil).instantiateViewController(withIdentifier: "GroupDetailViewController") as? GroupDetailViewController else { return }
        
        viewController.inject(service: service)
        viewController.group = group
        viewController.todos = todos.filter { $0.groupId == group.groupId }
        viewController.writeGroupDelegate = self
        
        navigationController?.hero.isEnabled = true
        navigationController?.hero.navigationAnimationType = .none
        
        performUIUpdatesOnMain {
            self.navigationController?.pushViewController(viewController, animated: true)
        }
    }
}

// MARK: - CAAnimationDelegate
extension HomeViewController: CAAnimationDelegate {
    func animationDidStop(_ anim: CAAnimation, finished flag: Bool) {
        gradientLayer.colors = currentColors
    }
}

// MARK: - UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout
extension HomeViewController: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return groups.count + 1
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if indexPath.row < groups.count {
            if let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "GroupCollectionViewCell", for: indexPath) as? GroupCollectionViewCell {
                let group = groups[indexPath.row]
                let todos = todos.filter { $0.groupId == group.groupId }
                cell.configure(with: group, todos: todos, delegate: self)
                return cell
            }
        } else {
            if let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "AddGroupCollectionViewCell", for: indexPath) as? AddGroupCollectionViewCell {
                cell.configure()
                return cell
            }
        }
        
        return UICollectionViewCell()
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        var cellSize: CGSize = collectionView.bounds.size
        cellSize.width -= collectionView.contentInset.left * 2
        cellSize.width -= collectionView.contentInset.right * 2
        return cellSize
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if indexPath.row < groups.count {
            moveToGroupDetail(with: groups[indexPath.row])
        } else {
            moveToAddGroup()
        }
    }
    
    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        // 카드 한 장을 넘길 때 실제로 움직이는 거리로 나눠야 그룹이 많아도 순번이 어긋나지 않는다.
        let layout = collectionView.collectionViewLayout
        let cardWidth = self.collectionView(collectionView, layout: layout, sizeForItemAt: IndexPath(item: 0, section: 0)).width
        let cardSpacing = (layout as? UICollectionViewFlowLayout)?.minimumLineSpacing ?? 0
        currentGroupIndex = Int(round(targetContentOffset.pointee.x / (cardWidth + cardSpacing)))
        updateBackground()
    }
}
// MARK: - GroupCollectionViewCellDelegate
extension HomeViewController: GroupCollectionViewCellDelegate {
    func completeTodo(with todo: TodoItem?, isComplete: Bool) {
        if isComplete {
            AnalyticsManager.shared.logEvent(.TAP_HOME_COMPLETE_TODO)
        } else {
            AnalyticsManager.shared.logEvent(.TAP_HOME_UNCOMPLETE_TODO)
        }
        
        guard let todo else { return }
        
        if homeService?.completeTodo(id: todo.todoId, isComplete: isComplete) == true {
            fetchDataAndUI()
        } else {
            Alert.showError(self, title: "할 일 완료")
        }
    } 
    
    func tappedGroup(with group: TodoGroup) {
        moveToGroupDetail(with: group)
    }
}

// MARK: - WriteGroupViewControllerDelegate
extension HomeViewController: WriteGroupViewControllerDelegate {
    func completeDeleteGroup() {
        popToSelf()
        
        performUIUpdatesOnMain {
            self.showToast(message: L10n.Toast.DeleteGroup.complete)
            self.fetchDataAndUI()
        }
    }
    
    func completeEditGroup(group: TodoGroup) {
        fetchDataAndUI()
    }
    
    func completeWriteGroup(group: TodoGroup) {
        self.showToast(message: L10n.Toast.WriteGroup.complete)
        fetchDataAndUI()
    }
}
