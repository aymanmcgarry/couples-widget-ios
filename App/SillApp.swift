import CloudKit
import SwiftUI
import UserNotifications

@main
struct SillApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Home()
                .onOpenURL { AppModel.shared.open($0) }
        }
        .onChange(of: phase) { _, new in
            if new == .active { Task { await AppModel.shared.refresh() } }
        }
    }
}

/// The real screens, or the same screens with the example partner.
private struct Home: View {
    var body: some View {
        let example = AppModel.shared.example
        RootView().environment(example ?? .shared).id(example != nil)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // Screens with a sky on top count as dark, so their clock is white. The keyboard sits on white.
        UITextField.appearance().keyboardAppearance = .light
        // Lets iCloud wake the app for new photos, even with alerts turned off.
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification info: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        guard CKNotification(fromRemoteNotificationDictionary: info) != nil else { return .noData }
        return await AppModel.shared.refresh() ? .newData : .noData
    }

    /// While the app is open the photo simply appears, so no banner is needed.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await AppModel.shared.refresh()
        return []
    }
}

/// Receives the invite link someone tapped, whether the app was closed or already open.
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        if let metadata = options.cloudKitShareMetadata { receive(metadata) }
    }

    func windowScene(_ scene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        receive(metadata)
    }

    private func receive(_ metadata: CKShare.Metadata) {
        let name = metadata.share[CKShare.SystemFieldKey.title] as? String ?? ""
        AppModel.shared.receive(Invitation(
            id: metadata.share.recordID.zoneID.zoneName,
            from: tidy(name, limit: Limits.name),
            fromID: metadata.ownerIdentity.userRecordID?.recordName,
            metadata: metadata
        ), isMine: metadata.participantRole == .owner)
    }
}
