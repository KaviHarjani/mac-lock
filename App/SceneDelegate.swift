import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        print("[DEBUG] SceneDelegate: willConnectTo called")
        guard let windowScene = (scene as? UIWindowScene) else {
            print("[DEBUG] ERROR: Could not cast to UIWindowScene")
            return
        }
        print("[DEBUG] WindowScene OK, creating window")

        window = UIWindow(windowScene: windowScene)
        print("[DEBUG] Window created, creating view controller")
        
        let deviceListVC = DeviceListViewController()
        print("[DEBUG] ViewController created, creating nav controller")
        let navigationController = UINavigationController(rootViewController: deviceListVC)
        print("[DEBUG] Nav controller created, setting root")
        
        window?.rootViewController = navigationController
        print("[DEBUG] Root set, making visible")
        window?.makeKeyAndVisible()
        print("[DEBUG] DONE - app should show now!")
    }

    func sceneDidDisconnect(_ scene: UIScene) {
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
    }

    func sceneWillResignActive(_ scene: UIScene) {
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
    }
}
