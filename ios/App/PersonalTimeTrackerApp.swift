import GoogleSignIn
import SwiftUI
import UIKit

@main
struct PersonalTimeTrackerApp: App {
    init() {
        configureListSurfaces()
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: GoogleOAuthConfiguration.iosClientID,
            serverClientID: GoogleOAuthConfiguration.webClientID
        )
        TimerAlarmService.shared.configure()
    }

    private func configureListSurfaces() {
        UITableView.appearance().backgroundColor = .black
        UITableViewCell.appearance().backgroundColor = .black
        UITableViewHeaderFooterView.appearance().backgroundColor = .black
        UICollectionView.appearance().backgroundColor = .black
        UICollectionViewCell.appearance().backgroundColor = .black
        UICollectionReusableView.appearance(
            whenContainedInInstancesOf: [UICollectionView.self]
        ).backgroundColor = .black
        UICollectionViewListCell.appearance(
            whenContainedInInstancesOf: [UICollectionView.self]
        ).backgroundColor = .black
        UIVisualEffectView.appearance(
            whenContainedInInstancesOf: [UICollectionView.self]
        ).backgroundColor = .black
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
            uiView.applyListSurface()
        }
    }

    final class ListSurfaceHostView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyListSurface()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            applyListSurface()
        }

        func applyListSurface() {
            guard let window else { return }
            applyListSurface(to: window, insideCollection: false)
        }

        private func applyListSurface(to view: UIView, insideCollection: Bool) {
            let isCollection = view is UICollectionView || view is UITableView
            if isCollection {
                view.backgroundColor = .black
            }
            if insideCollection {
                if let tableCell = view as? UITableViewCell {
                    tableCell.backgroundColor = .black
                    tableCell.backgroundConfiguration = .clear()
                    tableCell.contentView.backgroundColor = .black
                } else if let collectionCell = view as? UICollectionViewCell {
                    collectionCell.backgroundColor = .black
                    collectionCell.backgroundConfiguration = .clear()
                    collectionCell.contentView.backgroundColor = .black
                } else if let header = view as? UITableViewHeaderFooterView {
                    view.backgroundColor = .black
                    header.backgroundView?.backgroundColor = .black
                    header.contentView.backgroundColor = .black
                } else if view is UICollectionReusableView {
                    view.backgroundColor = .black
                }
                if let visualEffectView = view as? UIVisualEffectView {
                    visualEffectView.effect = nil
                    visualEffectView.backgroundColor = .black
                }
            }
            view.subviews.forEach {
                applyListSurface(
                    to: $0,
                    insideCollection: insideCollection || isCollection
                )
            }
        }
    }
}
