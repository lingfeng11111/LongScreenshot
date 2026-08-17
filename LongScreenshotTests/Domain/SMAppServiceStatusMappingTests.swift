import ServiceManagement
import XCTest
@testable import LongScreenshot

@available(macOS 13.0, *)
final class SMAppServiceStatusMappingTests: XCTestCase {
    func testSMAppServiceStatesMapToDomainStates() {
        XCTAssertEqual(SMAppServiceLoginItemService.mapStatus(.enabled), .enabled)
        XCTAssertEqual(SMAppServiceLoginItemService.mapStatus(.requiresApproval), .requiresApproval)
        XCTAssertEqual(SMAppServiceLoginItemService.mapStatus(.notRegistered), .notRegistered)
        XCTAssertEqual(SMAppServiceLoginItemService.mapStatus(.notFound), .notFound)
    }
}
