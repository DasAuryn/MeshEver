import Foundation

/// Host-only policy tests: compile together with ChatNotifications.swift using
/// swiftc, without launching an iOS app, simulator or notification prompt.
private final class Harness {
  let defaults: UserDefaults
  var active = false
  var permission = ChatNotificationPermission.undetermined
  var states: [ChatNotificationPermission] = []
  var requests = 0
  var reads = 0
  var deferReads = false
  var pendingReads: [(ChatNotificationPermission) -> Void] = []
  var pendingRequest: (() -> Void)?
  var attempted: Bool { defaults.bool(forKey: "attempted") }

  init(defaults: UserDefaults) { self.defaults = defaults }

  func coordinator() -> ChatNotificationAuthorization {
    ChatNotificationAuthorization(
      hasAttempted: { self.attempted },
      recordAttempt: { self.defaults.set(true, forKey: "attempted") },
      isActive: { self.active },
      read: { completion in
        self.reads += 1
        if self.deferReads { self.pendingReads.append(completion) }
        else { completion(self.permission) }
      },
      request: { completion in
        precondition(self.active, "Permission requested outside foreground")
        precondition(self.attempted, "Attempt must be durable before OS request")
        self.requests += 1
        self.pendingRequest = completion
      },
      changed: { self.states.append($0) }
    )
  }

  func finishRequest(_ result: ChatNotificationPermission) {
    permission = result
    let completion = pendingRequest
    pendingRequest = nil
    completion?()
  }
}

@main
private enum Tests {
  static func isolated(_ body: (Harness, String) -> Void) {
    let suite = "meshever.notification-test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    body(Harness(defaults: defaults), suite)
  }

  static func main() {
    isolated { harness, _ in
      harness.active = true
      let flow = harness.coordinator()
      flow.becameActive()
      precondition(harness.reads == 0, "Native construction must not ask before initialize")
      flow.initialize { precondition($0 == .undetermined) }
      precondition(harness.requests == 1)
      flow.becameActive()
      flow.initialize { _ in }
      precondition(harness.requests == 1, "Repeated activation while prompting must not ask twice")
      harness.finishRequest(.allowed)
      precondition(harness.states.last == .allowed, "Grant must publish enabled permission")
    }
    isolated { harness, _ in
      let flow = harness.coordinator()
      flow.initialize { _ in }
      precondition(harness.requests == 0 && !harness.attempted)
      flow.becameActive()
      precondition(harness.requests == 0 && !harness.attempted)
      harness.active = true
      flow.becameActive()
      precondition(harness.requests == 1 && harness.attempted)
      harness.finishRequest(.denied)
      precondition(harness.states.last == .denied)
    }
    isolated { harness, suite in
      harness.active = true
      let flow = harness.coordinator()
      flow.initialize { _ in }
      harness.finishRequest(.denied)
      flow.becameActive()
      precondition(harness.requests == 1)
      let restarted = Harness(defaults: UserDefaults(suiteName: suite)!)
      restarted.active = true
      restarted.permission = .denied
      let restartedFlow = restarted.coordinator()
      restartedFlow.initialize { _ in }
      precondition(restarted.requests == 0 && restarted.attempted)
      // Even a failed OS request/process loss leaving status undetermined is
      // persisted as attempted, rather than reopening the prompt on restart.
      restarted.permission = .undetermined
      restartedFlow.becameActive()
      precondition(restarted.requests == 0)
    }
    isolated { harness, _ in
      harness.active = true
      harness.deferReads = true
      let flow = harness.coordinator()
      flow.initialize { _ in }
      harness.active = false
      harness.pendingReads.removeFirst()(.undetermined)
      precondition(harness.requests == 0 && !harness.attempted,
        "An app backgrounded while reading settings must wait for foreground")
      harness.active = true
      flow.becameActive()
      harness.pendingReads.removeFirst()(.undetermined)
      precondition(harness.requests == 1)
    }
    isolated { harness, _ in
      harness.active = true
      harness.permission = .allowed
      let flow = harness.coordinator()
      flow.initialize { precondition($0 == .allowed) }
      precondition(harness.requests == 0 && harness.attempted)
      precondition(harness.states.last == .allowed)
      harness.permission = .denied
      flow.becameActive()
      precondition(harness.states.last == .denied)
      harness.permission = .allowed
      flow.becameActive()
      precondition(harness.states.last == .allowed,
        "iOS Settings changes must propagate when returning to foreground")
    }
    isolated { harness, _ in
      harness.active = true
      harness.deferReads = true
      let flow = harness.coordinator()
      flow.initialize { _ in }
      flow.becameActive()
      harness.pendingReads.removeFirst()(.allowed)
      precondition(harness.states.isEmpty, "Superseded settings query must not publish stale state")
      harness.pendingReads.removeFirst()(.denied)
      precondition(harness.states == [.denied] && harness.requests == 0)
    }
    isolated { harness, _ in
      harness.active = true
      let flow = harness.coordinator()
      flow.initialize { _ in }
      harness.finishRequest(.undetermined)
      flow.becameActive()
      flow.initialize { _ in }
      precondition(harness.requests == 1,
        "Authorization errors must not turn each activation into another request")
    }
    print("7 native notification authorization scenarios passed")
  }
}
