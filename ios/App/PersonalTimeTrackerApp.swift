import GoogleSignIn
import SwiftUI
import UIKit

@main
struct PersonalTimeTrackerApp: App {
    init() {
        configureListSurfaces()
        configureNavigationTitleAppearance()
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: GoogleOAuthConfiguration.iosClientID,
            serverClientID: GoogleOAuthConfiguration.webClientID
        )
        TimerAlarmService.shared.configure()
    }

    private func configureNavigationTitleAppearance() {
        let largeTitleFont = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(
            for: UIFont.systemFont(ofSize: 40.8, weight: .bold)
        )
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: largeTitleFont]
    }

    private func configureListSurfaces() {
        UITableView.appearance().backgroundColor = .black
        UITableViewCell.appearance().backgroundColor = .black
        UITableViewHeaderFooterView.appearance().backgroundColor = .black
        UICollectionView.appearance().backgroundColor = .black
        UICollectionView.appearance(
            whenContainedInInstancesOf: [UIDatePicker.self]
        ).backgroundColor = .clear
        UICollectionViewCell.appearance(
            whenContainedInInstancesOf: [UIDatePicker.self]
        ).backgroundColor = .clear
        if #available(iOS 16.0, *) {
            UICalendarView.appearance().backgroundColor = .clear
        }
        UICollectionReusableView.appearance(
            whenContainedInInstancesOf: [UICollectionView.self]
        ).backgroundColor = .black
        UICollectionReusableView.appearance(
            whenContainedInInstancesOf: [UIDatePicker.self, UICollectionView.self]
        ).backgroundColor = .clear
        UICollectionViewListCell.appearance(
            whenContainedInInstancesOf: [UICollectionView.self]
        ).backgroundColor = .black
        UICollectionViewListCell.appearance(
            whenContainedInInstancesOf: [UIDatePicker.self, UICollectionView.self]
        ).backgroundColor = .clear
        UIVisualEffectView.appearance(
            whenContainedInInstancesOf: [UIDatePicker.self, UICollectionView.self]
        ).backgroundColor = .clear
        UIVisualEffectView.appearance(
            whenContainedInInstancesOf: [UITableView.self]
        ).backgroundColor = .black
    }

    var body: some Scene {
        WindowGroup {
            TimerView()
        }
    }

    struct ListSurfaceResolver: UIViewRepresentable {
        func makeUIView(context: Context) -> ListSurfaceHostView {
            ListSurfaceHostView()
        }

        func updateUIView(_ uiView: ListSurfaceHostView, context: Context) {
            uiView.applyListSurfaceIfNeeded()
        }
    }

    final class ListSurfaceHostView: UIView {
        private weak var styledWindow: UIWindow?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyListSurfaceIfNeeded()
        }

        func applyListSurfaceIfNeeded() {
            guard let window, window !== styledWindow else { return }
            styledWindow = window
            applyListSurface(to: window, insideCollection: false, insideDatePicker: false)
        }

        private func applyListSurface(
            to view: UIView,
            insideCollection: Bool,
            insideDatePicker: Bool
        ) {
            let isDatePicker = view is UIDatePicker || view is UICalendarView
            let isInsideDatePicker = insideDatePicker || isDatePicker
            let surfaceColor: UIColor = isInsideDatePicker
                ? .clear
                : .black
            let isCollection = view is UICollectionView || view is UITableView
            if isCollection {
                view.backgroundColor = surfaceColor
            }
            if insideCollection {
                if let tableCell = view as? UITableViewCell {
                    tableCell.backgroundColor = surfaceColor
                    tableCell.backgroundConfiguration = .clear()
                    tableCell.contentView.backgroundColor = surfaceColor
                } else if let collectionCell = view as? UICollectionViewCell {
                    collectionCell.backgroundColor = surfaceColor
                    collectionCell.backgroundConfiguration = .clear()
                    collectionCell.contentView.backgroundColor = surfaceColor
                } else if let header = view as? UITableViewHeaderFooterView {
                    view.backgroundColor = surfaceColor
                    header.backgroundView?.backgroundColor = surfaceColor
                    header.contentView.backgroundColor = surfaceColor
                } else if view is UICollectionReusableView {
                    view.backgroundColor = surfaceColor
                }
                if let visualEffectView = view as? UIVisualEffectView {
                    if !isInsideDatePicker {
                        visualEffectView.effect = nil
                    }
                    visualEffectView.backgroundColor = surfaceColor
                }
            }
            view.subviews.forEach {
                applyListSurface(
                    to: $0,
                    insideCollection: insideCollection || isCollection,
                    insideDatePicker: isInsideDatePicker
                )
            }
        }
    }
}
