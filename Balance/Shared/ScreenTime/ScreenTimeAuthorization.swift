import Combine
import Foundation
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
#endif

/// What iOS reports about this app's Screen Time access.
public enum ScreenTimeSystemStatus: Equatable, Sendable {
    case notDetermined
    case denied
    case approved
}

/// Why a Screen Time request ended without access.
public enum ScreenTimeRequestFailure: Error, Equatable, CaseIterable, Sendable {
    case declined
    case restricted
    case passcodeRequired
    case networkRequired
    case accountRequired
    case conflictingApp
    case notConfirmed
    case unavailable

    /// Only a refusal counts as denied. Everything else is a failure the person did not choose.
    public var permissionState: ScreenTimePermissionState {
        switch self {
        case .declined: return .denied
        case .restricted: return .restricted
        case .passcodeRequired, .networkRequired, .accountRequired, .conflictingApp, .notConfirmed, .unavailable:
            return .simulatorOrEntitlementUnavailable
        }
    }

    public var userMessage: String {
        switch self {
        case .declined, .restricted, .unavailable:
            return permissionState.userGuidance
        case .passcodeRequired:
            return "Screen Time access needs a device passcode. Set one in iOS Settings, then try again."
        case .networkRequired:
            return "Screen Time access needs an internet connection to set up. Connect, then try again."
        case .accountRequired:
            return "Screen Time access needs an iCloud account. Sign in through iOS Settings, then try again."
        case .conflictingApp:
            return "Another app already manages Screen Time on this device. Turn off its access, then try again."
        case .notConfirmed:
            return "iOS did not confirm Screen Time access. Try again, or log time by hand."
        }
    }
}

/// The part of Family Controls that asks for access, so tests can stand in for iOS.
@MainActor
public protocol ScreenTimeAuthorizing {
    var currentStatus: ScreenTimeSystemStatus { get }
    /// Fires when iOS changes the status, including shortly after launch.
    var statusChanges: AnyPublisher<Void, Never> { get }
    /// Shows the system prompt if iOS needs an answer. Throws when access was not granted.
    func requestAuthorization() async throws
}

#if canImport(FamilyControls) && os(iOS)
@MainActor
public struct SystemScreenTimeAuthorizer: ScreenTimeAuthorizing {
    public init() {}

    public var currentStatus: ScreenTimeSystemStatus {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .approved, .approvedWithDataAccess: return .approved
        case .denied: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }

    public var statusChanges: AnyPublisher<Void, Never> {
        // @Published fires before the new value is stored, so deliver on the next main-queue turn.
        AuthorizationCenter.shared.$authorizationStatus
            .removeDuplicates()
            .map { _ in () }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    public func requestAuthorization() async throws {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch let error as FamilyControlsError {
            throw Self.failure(for: error)
        }
    }

    static func failure(for error: FamilyControlsError) -> ScreenTimeRequestFailure {
        switch error {
        case .authorizationCanceled: return .declined
        case .restricted: return .restricted
        case .authenticationMethodUnavailable: return .passcodeRequired
        case .networkError: return .networkRequired
        case .invalidAccountType: return .accountRequired
        case .authorizationConflict: return .conflictingApp
        default: return .unavailable
        }
    }
}
#else
@MainActor
public struct SystemScreenTimeAuthorizer: ScreenTimeAuthorizing {
    public init() {}
    public var currentStatus: ScreenTimeSystemStatus { .notDetermined }
    public var statusChanges: AnyPublisher<Void, Never> { Empty().eraseToAnyPublisher() }
    public func requestAuthorization() async throws { throw ScreenTimeRequestFailure.unavailable }
}
#endif
