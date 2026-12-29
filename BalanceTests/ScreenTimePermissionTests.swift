import Combine
import XCTest
@testable import Balance

/// Stands in for iOS: returns a chosen status, or throws a chosen error.
@MainActor
private final class FakeAuthorizer: ScreenTimeAuthorizing {
    var currentStatus: ScreenTimeSystemStatus
    var statusAfterRequest: ScreenTimeSystemStatus?
    var error: Error?
    private(set) var requestCount = 0
    let changes = PassthroughSubject<Void, Never>()
    var statusChanges: AnyPublisher<Void, Never> { changes.eraseToAnyPublisher() }

    init(status: ScreenTimeSystemStatus = .notDetermined, statusAfterRequest: ScreenTimeSystemStatus? = nil, error: Error? = nil) {
        self.currentStatus = status
        self.statusAfterRequest = statusAfterRequest
        self.error = error
    }

    func requestAuthorization() async throws {
        requestCount += 1
        if let error { throw error }
        if let statusAfterRequest { currentStatus = statusAfterRequest }
    }
}

private struct UnknownSystemError: Error {}

@MainActor
final class ScreenTimePermissionTests: XCTestCase {

    private func makeStore(source: DataSourceProvenance = .manualOnly) -> AppDataStore {
        let store = AppDataStore(inMemoryOnly: true)
        store.preferences.activeDataSource = source
        return store
    }

    // MARK: - Request outcomes

    func testApprovalTurnsOnLiveScreenTime() async {
        let store = makeStore()
        let service = ScreenTimeAuthorizationService(authorizer: FakeAuthorizer(statusAfterRequest: .approved))

        await service.requestIndividualAuthorization(store: store)

        XCTAssertEqual(store.permissionState, .authorized)
        XCTAssertEqual(store.preferences.activeDataSource, .liveScreenTime)
        XCTAssertTrue(service.systemAuthorizationApproved)
        XCTAssertNil(service.lastRequestFailure)
        XCTAssertFalse(service.isRequestingAuthorization)
    }

    func testEveryFailureStaysUnauthorizedAndExplainsItself() async {
        for failure in ScreenTimeRequestFailure.allCases {
            let store = makeStore()
            let service = ScreenTimeAuthorizationService(authorizer: FakeAuthorizer(error: failure))

            await service.requestIndividualAuthorization(store: store)

            XCTAssertNotEqual(store.permissionState, .authorized, "\(failure)")
            XCTAssertEqual(store.permissionState, failure.permissionState, "\(failure)")
            XCTAssertEqual(store.preferences.activeDataSource, .manualOnly, "\(failure)")
            XCTAssertFalse(service.systemAuthorizationApproved, "\(failure)")
            XCTAssertEqual(service.accessMessage(for: store.permissionState), failure.userMessage, "\(failure)")
            XCTAssertFalse(failure.userMessage.isEmpty, "\(failure)")
        }
    }

    func testDecliningTheSystemPromptShowsAsDenied() async {
        let store = makeStore()
        let service = ScreenTimeAuthorizationService(authorizer: FakeAuthorizer(error: ScreenTimeRequestFailure.declined))
        await service.requestIndividualAuthorization(store: store)
        XCTAssertEqual(store.permissionState, .denied)
    }

    func testUnknownErrorIsNotTreatedAsApproval() async {
        let store = makeStore()
        let service = ScreenTimeAuthorizationService(authorizer: FakeAuthorizer(error: UnknownSystemError()))
        await service.requestIndividualAuthorization(store: store)
        XCTAssertEqual(store.permissionState, .simulatorOrEntitlementUnavailable)
        XCTAssertEqual(service.lastRequestFailure, .unavailable)
    }

    func testRequestThatReturnsWithoutApprovalIsNotTreatedAsApproval() async {
        let cases: [(ScreenTimeSystemStatus, ScreenTimeRequestFailure)] = [
            (.notDetermined, .notConfirmed),
            (.denied, .declined)
        ]
        for (status, expected) in cases {
            let store = makeStore()
            let service = ScreenTimeAuthorizationService(authorizer: FakeAuthorizer(statusAfterRequest: status))
            await service.requestIndividualAuthorization(store: store)
            XCTAssertEqual(service.lastRequestFailure, expected)
            XCTAssertNotEqual(store.permissionState, .authorized)
        }
    }

    func testRetryAfterDenialAsksAgainAndCanSucceed() async {
        let store = makeStore()
        let authorizer = FakeAuthorizer(statusAfterRequest: .approved, error: ScreenTimeRequestFailure.declined)
        let service = ScreenTimeAuthorizationService(authorizer: authorizer)

        await service.requestIndividualAuthorization(store: store)
        XCTAssertEqual(store.permissionState, .denied)

        authorizer.error = nil
        await service.requestIndividualAuthorization(store: store)

        XCTAssertEqual(authorizer.requestCount, 2)
        XCTAssertEqual(store.permissionState, .authorized)
        XCTAssertNil(service.lastRequestFailure)
    }

    // MARK: - Syncing with iOS

    func testSavedApprovalIsDroppedWhenIOSDoesNotConfirmIt() {
        let cases: [(ScreenTimeSystemStatus, ScreenTimePermissionState)] = [
            (.notDetermined, .notDetermined),
            (.denied, .denied)
        ]
        for (status, expected) in cases {
            let store = makeStore(source: .liveScreenTime)
            store.permissionState = .authorized
            ScreenTimeAuthorizationService(authorizer: FakeAuthorizer(status: status)).syncCurrentStatus(into: store)
            XCTAssertEqual(store.permissionState, expected)
        }
    }

    func testSavedRefusalSurvivesNotDeterminedStatus() {
        for saved in [ScreenTimePermissionState.denied, .restricted, .simulatorOrEntitlementUnavailable] {
            XCTAssertEqual(ScreenTimeAuthorizationService.reconciledState(system: .notDetermined, saved: saved), saved)
        }
    }

    func testStatusChangeFromIOSUpdatesTheStore() {
        let store = makeStore()
        store.permissionState = .denied
        let authorizer = FakeAuthorizer(status: .denied)
        let service = ScreenTimeAuthorizationService(authorizer: authorizer)
        service.startObservingSystemStatus(into: store)

        authorizer.currentStatus = .approved
        authorizer.changes.send()

        XCTAssertEqual(store.permissionState, .authorized)
        XCTAssertEqual(store.preferences.activeDataSource, .liveScreenTime)
    }

    func testLateStatusAtLaunchKeepsAChosenManualLog() {
        let store = makeStore(source: .manualOnly)
        store.permissionState = .authorized
        let authorizer = FakeAuthorizer(status: .notDetermined)
        let service = ScreenTimeAuthorizationService(authorizer: authorizer)

        service.syncCurrentStatus(into: store)
        authorizer.currentStatus = .approved
        service.syncCurrentStatus(into: store)

        XCTAssertEqual(store.permissionState, .authorized)
        XCTAssertEqual(store.preferences.activeDataSource, .manualOnly)
    }

    // MARK: - Sample data stays out of real use

    func testRefreshNeverAddsSampleDataToLiveScreenTime() async {
        for state in ScreenTimePermissionState.allCases {
            let store = makeStore(source: .liveScreenTime)
            store.permissionState = state
            await store.refreshActivityData()
            XCTAssertFalse(store.personalBuckets.contains { $0.sourceType == .sampleSeed }, "\(state)")
        }
    }

    func testRefreshWithoutAccessIsNotReportedAsFresh() async {
        let store = makeStore(source: .liveScreenTime)
        store.permissionState = .denied
        await store.refreshActivityData()
        XCTAssertEqual(store.refreshState.status, .stale)
        XCTAssertEqual(store.refreshState.failureCategory, .permissionRevoked)

        store.permissionState = .simulatorOrEntitlementUnavailable
        await store.refreshActivityData()
        XCTAssertEqual(store.refreshState.status, .stale)
        XCTAssertEqual(store.refreshState.failureCategory, .simulatorUnsupported)
    }

    func testManualLogRefreshesWithoutAccess() async {
        let store = makeStore(source: .manualOnly)
        store.permissionState = .denied
        await store.refreshActivityData()
        XCTAssertEqual(store.refreshState.status, .fresh)
        XCTAssertEqual(store.refreshState.failureCategory, .none)
    }

    func testSampleDataSavedByEarlierVersionsIsRemoved() {
        let now = Date()
        let store = makeStore(source: .liveScreenTime)
        store.personalBuckets = SampleDataGenerator.sampleUsageBuckets(calendar: store.activeCalendar, now: now)
        store.recordAppSession(tokenID: "token.fc.app.real", minutes: 5, at: now)

        store.removeSampleBucketsFromPersonalData()

        XCTAssertEqual(store.personalBuckets.map(\.appTokenID), ["token.fc.app.real"])
    }

    func testSampleModeStillShowsSampleData() async {
        let store = makeStore(source: .sampleData)
        await store.refreshActivityData()
        XCTAssertFalse(store.activeBuckets.isEmpty)
        XCTAssertTrue(store.personalBuckets.isEmpty)
    }
}
