import Flutter
import MapKit
import UIKit

final class NodeMapViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    NodeMapPlatformView(frame: frame, viewId: viewId, arguments: args, messenger: messenger)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private final class NodeMapPlatformView: NSObject, FlutterPlatformView, MKMapViewDelegate {
  private let map: LayoutMapView
  private let channel: FlutterMethodChannel
  private var nodes: [String: NodeAnnotation] = [:]
  private var phonePosition: PhoneMapAnnotation?
  private var fittedInitialNodes = false

  init(frame: CGRect, viewId: Int64, arguments: Any?, messenger: FlutterBinaryMessenger) {
    map = LayoutMapView(frame: frame)
    channel = FlutterMethodChannel(name: "app.meshever/node_map/\(viewId)", binaryMessenger: messenger)
    super.init()
    map.delegate = self
    map.showsUserLocation = false
    map.showsCompass = true
    map.showsScale = true
    map.register(MKMarkerAnnotationView.self, forAnnotationViewWithReuseIdentifier: "node")
    map.onLayout = { [weak self] in self?.fitInitialNodesIfNeeded() }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      switch call.method {
      case "setNodes":
        self.setNodes(call.arguments)
        result(nil)
      case "setMapType":
        self.setMapType(call.arguments as? String)
        result(nil)
      case "fitAll":
        self.fitAll(animated: true)
        result(nil)
      case "setPhonePosition":
        self.setPhonePosition(call.arguments)
        result(nil)
      case "centerPhone":
        self.centerPhone()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let values = arguments as? [String: Any]
    setMapType(values?["mapType"] as? String)
    setNodes(values?["nodes"])
    setPhonePosition(values?["phonePosition"])
  }

  deinit {
    channel.setMethodCallHandler(nil)
    map.delegate = nil
    map.onLayout = nil
  }

  func view() -> UIView { map }

  private func setMapType(_ type: String?) {
    let satellite = type == "satellite"
    if #available(iOS 16.0, *) {
      if satellite {
        map.preferredConfiguration = MKImageryMapConfiguration()
      } else {
        map.preferredConfiguration = MKStandardMapConfiguration()
      }
    } else {
      map.mapType = satellite ? .satellite : .standard
    }
  }

  private func setNodes(_ payload: Any?) {
    guard let rows = payload as? [[String: Any]] else { return }
    var next: [String: NodeAnnotation] = [:]
    for row in rows {
      guard let node = NodeAnnotation(row: row) else { continue }
      if let existing = nodes[node.identity] {
        existing.update(from: node)
        next[node.identity] = existing
        if let marker = map.view(for: existing) as? MKMarkerAnnotationView {
          configure(marker, node: existing)
        }
      } else {
        next[node.identity] = node
      }
    }
    let removed = nodes.values.filter { next[$0.identity] == nil }
    let added = next.values.filter { nodes[$0.identity] == nil }
    map.removeAnnotations(removed)
    nodes = next
    map.addAnnotations(added)
    fitInitialNodesIfNeeded()
  }

  private func fitInitialNodesIfNeeded() {
    guard !fittedInitialNodes, (!nodes.isEmpty || phonePosition != nil),
      map.bounds.width > 0, map.bounds.height > 0 else { return }
    fittedInitialNodes = true
    fitAll(animated: false)
  }

  private func fitAll(animated: Bool) {
    var annotations: [MKAnnotation] = nodes.values.map { $0 as MKAnnotation }
    if let phonePosition { annotations.append(phonePosition) }
    guard let first = annotations.first else { return }
    if annotations.allSatisfy({
      $0.coordinate.latitude == first.coordinate.latitude &&
        $0.coordinate.longitude == first.coordinate.longitude
    }) {
      map.setRegion(MKCoordinateRegion(
        center: first.coordinate,
        latitudinalMeters: 2500,
        longitudinalMeters: 2500
      ), animated: animated)
    } else {
      map.showAnnotations(annotations, animated: animated)
    }
  }

  func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
    if let phone = annotation as? PhoneMapAnnotation {
      let marker = mapView.dequeueReusableAnnotationView(withIdentifier: "phone")
        ?? MKAnnotationView(annotation: phone, reuseIdentifier: "phone")
      marker.annotation = phone
      marker.bounds = CGRect(x: 0, y: 0, width: 20, height: 20)
      marker.backgroundColor = UIColor(red: 0.26, green: 0.52, blue: 0.96, alpha: 1)
      marker.layer.cornerRadius = 10
      marker.layer.borderWidth = 2
      marker.layer.borderColor = UIColor.white.cgColor
      marker.canShowCallout = true
      marker.displayPriority = .required
      marker.zPriority = .max
      marker.accessibilityLabel = phone.title
      return marker
    }
    guard let node = annotation as? NodeAnnotation else { return nil }
    let marker = mapView.dequeueReusableAnnotationView(withIdentifier: "node", for: node)
      as! MKMarkerAnnotationView
    configure(marker, node: node)
    return marker
  }

  private func setPhonePosition(_ payload: Any?) {
    guard let row = payload as? [String: Any],
      let latitude = row["latitude"] as? Double,
      let longitude = row["longitude"] as? Double,
      let approximate = row["approximate"] as? Bool,
      let label = row["label"] as? String,
      latitude.isFinite, longitude.isFinite,
      CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
    else {
      if let phonePosition { map.removeAnnotation(phonePosition) }
      phonePosition = nil
      return
    }
    let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    if let phonePosition {
      phonePosition.coordinate = coordinate
      phonePosition.title = label
      phonePosition.approximate = approximate
    } else {
      let annotation = PhoneMapAnnotation(coordinate: coordinate, title: label, approximate: approximate)
      phonePosition = annotation
      map.addAnnotation(annotation)
    }
    fitInitialNodesIfNeeded()
  }

  private func centerPhone() {
    guard let phonePosition else { return }
    let distance = phonePosition.approximate ? 7000.0 : 1200.0
    map.setRegion(MKCoordinateRegion(
      center: phonePosition.coordinate,
      latitudinalMeters: distance,
      longitudinalMeters: distance
    ), animated: true)
  }

  private func configure(_ marker: MKMarkerAnnotationView, node: NodeAnnotation) {
    switch node.slotIndex {
    case 0: marker.markerTintColor = UIColor(red: 0.20, green: 0.65, blue: 0.53, alpha: 1)
    case 1: marker.markerTintColor = UIColor(red: 0.46, green: 0.50, blue: 0.88, alpha: 1)
    default: marker.markerTintColor = UIColor(red: 0.80, green: 0.48, blue: 0.16, alpha: 1)
    }
    marker.glyphText = node.markerLabel
    marker.titleVisibility = .hidden
    marker.subtitleVisibility = .hidden
    marker.displayPriority = node.isSelf ? .required : .defaultHigh
    marker.canShowCallout = true
    marker.rightCalloutAccessoryView = UIButton(type: .detailDisclosure)
    let detail = UILabel()
    detail.numberOfLines = 0
    detail.font = UIFont.preferredFont(forTextStyle: .caption1)
    detail.adjustsFontForContentSizeCategory = true
    detail.text = node.detail
    marker.detailCalloutAccessoryView = detail
    marker.accessibilityLabel = "\(node.title ?? node.nodeId). \(node.detail)"
  }

  func mapView(
    _ mapView: MKMapView,
    annotationView view: MKAnnotationView,
    calloutAccessoryControlTapped control: UIControl
  ) {
    guard let node = view.annotation as? NodeAnnotation else { return }
    // Finish the native callout interaction before Flutter presents its dialog.
    // The same map and camera remain alive behind that route.
    mapView.deselectAnnotation(node, animated: false)
    channel.invokeMethod("nodeSelected", arguments: node.identity)
  }

  func mapViewDidFinishLoadingMap(_ mapView: MKMapView) {
    channel.invokeMethod("mapLoaded", arguments: nil)
  }

  func mapViewDidFailLoadingMap(_ mapView: MKMapView, withError error: Error) {
    channel.invokeMethod("mapError", arguments: nil)
  }
}

private final class PhoneMapAnnotation: NSObject, MKAnnotation {
  @objc dynamic var coordinate: CLLocationCoordinate2D
  @objc dynamic var title: String?
  var approximate: Bool

  init(coordinate: CLLocationCoordinate2D, title: String, approximate: Bool) {
    self.coordinate = coordinate
    self.title = title
    self.approximate = approximate
    super.init()
  }
}

private final class LayoutMapView: MKMapView {
  var onLayout: (() -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    onLayout?()
  }
}

private final class NodeAnnotation: NSObject, MKAnnotation {
  let identity: String
  let nodeId: String
  var markerLabel: String
  @objc dynamic var coordinate: CLLocationCoordinate2D
  @objc dynamic var title: String?
  @objc dynamic var subtitle: String?
  var slotIndex: Int
  var deviceName: String
  var lastSeen: Date?
  var isSelf: Bool

  init?(row: [String: Any]) {
    guard let identity = row["id"] as? String, !identity.isEmpty,
      let nodeId = row["nodeId"] as? String, !nodeId.isEmpty,
      let name = row["name"] as? String,
      let slot = row["slotIndex"] as? Int, (0...2).contains(slot),
      let latitude = row["latitude"] as? Double, latitude.isFinite,
      let longitude = row["longitude"] as? Double, longitude.isFinite
    else { return nil }
    let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
    self.identity = identity
    self.nodeId = nodeId
    self.coordinate = coordinate
    self.title = name.isEmpty ? nodeId : name
    let label = (row["markerLabel"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    self.markerLabel = String((label?.isEmpty == false ? label! : (name.isEmpty ? nodeId : name)).prefix(4))
    self.slotIndex = slot
    let sourceName = (row["deviceName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let deviceName = sourceName?.isEmpty == false
      ? sourceName! : NSLocalizedString("map.radio", comment: "Unknown source radio name")
    self.deviceName = deviceName
    self.isSelf = row["isSelf"] as? Bool ?? false
    if let milliseconds = row["lastSeen"] as? NSNumber {
      lastSeen = Date(timeIntervalSince1970: milliseconds.doubleValue / 1000)
    }
    subtitle = "\(deviceName) · \(nodeId)"
    super.init()
  }

  func update(from node: NodeAnnotation) {
    coordinate = node.coordinate
    title = node.title
    markerLabel = node.markerLabel
    subtitle = node.subtitle
    slotIndex = node.slotIndex
    deviceName = node.deviceName
    lastSeen = node.lastSeen
    isSelf = node.isSelf
  }

  var detail: String {
    var result = "\(deviceName) · \(nodeId)"
    if isSelf { result += "\n" + NSLocalizedString("map.own_radio", comment: "Connected radio marker") }
    if let lastSeen {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
      formatter.dateStyle = .short
      formatter.timeStyle = .short
      result += "\n" + String(format: NSLocalizedString("map.last_seen", comment: "Last received timestamp"), formatter.string(from: lastSeen))
    } else {
      result += "\n" + NSLocalizedString("map.unknown_time", comment: "No received timestamp")
    }
    return result
  }
}
