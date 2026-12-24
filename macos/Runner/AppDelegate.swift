import Cocoa
import CoreLocation
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // On recent macOS, the location permission reads as "not determined" until
  // the app has created a CLLocationManager and CoreLocation has synced it.
  // geolocator reads the permission before creating one, so it reported
  // "denied" even when the user had allowed location. Creating a manager at
  // launch (no request, no prompt) lets the real permission come through.
  private let locationPermissionWarmUp = CLLocationManager()

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
