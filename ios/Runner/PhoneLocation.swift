import CoreLocation
import Flutter

/// One explicit snapshot. No background tracking or automatic radio writes.
final class PhoneLocation: NSObject, CLLocationManagerDelegate {
  private let channel: FlutterMethodChannel
  private var manager: CLLocationManager?
  private var pending: FlutterResult?
  private var timeout: DispatchWorkItem?
  private var approximate = true
  private var started = false
  private var permissionRequested = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "app.meshever/phone_location", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(FlutterError(code: "unavailable", message: nil, details: nil)) }
      if call.method == "cancel" {
        if self.pending != nil { self.fail("cancelled") }
        result(nil)
        return
      }
      guard call.method == "current" else { return result(FlutterMethodNotImplemented) }
      guard self.pending == nil else { return result(FlutterError(code: "busy", message: nil, details: nil)) }
      self.pending = result
      self.approximate = (call.arguments as? [String: Any])?["approximate"] as? Bool ?? true
      self.started = false
      self.permissionRequested = false
      let manager = CLLocationManager()
      self.manager = manager
      manager.delegate = self
      manager.desiredAccuracy = self.approximate ? kCLLocationAccuracyReduced : kCLLocationAccuracyNearestTenMeters
      let timeout = DispatchWorkItem { [weak self, weak manager] in
        guard let self, let manager, self.manager === manager, self.pending != nil else { return }
        self.fail("timeout")
      }
      self.timeout = timeout
      DispatchQueue.main.asyncAfter(deadline: .now() + 40, execute: timeout)
      self.authorize(manager)
    }
  }

  private func authorize(_ manager: CLLocationManager) {
    guard pending != nil, self.manager === manager else { return }
    switch manager.authorizationStatus {
    case .notDetermined:
      guard !permissionRequested else { return }
      permissionRequested = true
      manager.requestWhenInUseAuthorization()
    case .denied: fail("denied")
    case .restricted: fail("restricted")
    case .authorizedAlways, .authorizedWhenInUse:
      guard !started else { return }
      started = true
      manager.requestLocation()
    @unknown default: fail("unavailable")
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { authorize(manager) }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard self.manager === manager, pending != nil, started else { return }
    let coarse = approximate || manager.accuracyAuthorization == .reducedAccuracy
    // Reduced accuracy intentionally updates only a few times per hour. A
    // one-minute cutoff rejects valid snapshots supplied by that privacy mode.
    let maximumAge: TimeInterval = coarse ? 3600 : 60
    guard let location = locations.last,
          CLLocationCoordinate2DIsValid(location.coordinate),
          location.coordinate.latitude.isFinite, location.coordinate.longitude.isFinite,
          location.horizontalAccuracy.isFinite, location.horizontalAccuracy >= 0,
          location.timestamp.timeIntervalSinceNow >= -maximumAge,
          location.timestamp.timeIntervalSinceNow <= 5 else {
      // requestLocation delivers once; an invalid result will not be replaced
      // by another update. Finish without waiting for an unrelated timeout.
      fail("unavailable")
      return
    }
    func grid(_ value: Double) -> Double { (value * 50).rounded() / 50 }
    var payload: [String: Any] = [
      "latitude": coarse ? grid(location.coordinate.latitude) : location.coordinate.latitude,
      "longitude": coarse ? grid(location.coordinate.longitude) : location.coordinate.longitude,
      "approximate": coarse
    ]
    if !coarse && location.verticalAccuracy.isFinite && location.verticalAccuracy > 0
        && location.altitude.isFinite
        && location.altitude >= Double(Int32.min) && location.altitude <= Double(Int32.max) {
      payload["altitudeMeters"] = location.altitude
    }
    finish(payload)
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard self.manager === manager, pending != nil else { return }
    if let error = error as? CLError, error.code == .denied { fail("denied") }
    else { fail("unavailable") }
  }

  private func fail(_ code: String) { finish(FlutterError(code: code, message: nil, details: nil)) }

  private func finish(_ value: Any?) {
    let result = pending
    pending = nil
    timeout?.cancel()
    timeout = nil
    let previousManager = manager
    manager = nil
    started = false
    permissionRequested = false
    previousManager?.delegate = nil
    previousManager?.stopUpdatingLocation()
    result?(value)
  }
}
