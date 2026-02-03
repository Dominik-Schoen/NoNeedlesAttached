import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    let controller = window?.rootViewController as! FlutterViewController
    GeneratedPluginRegistrant.register(with: self)
    TouchStream.attach(to: controller)
    return ok
  }
}
