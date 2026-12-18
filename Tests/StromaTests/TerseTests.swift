import XCTest
@testable import Stroma

final class TerseTests: XCTestCase {
    func testDurationPicksTheLargestUnitThatFits() {
        XCTAssertEqual(Terse.duration(0), "<1s")        // the "-0 min" case
        XCTAssertEqual(Terse.duration(0.4), "<1s")
        XCTAssertEqual(Terse.duration(0.6), "1s")
        XCTAssertEqual(Terse.duration(45), "45s")
        XCTAssertEqual(Terse.duration(59.4), "59s")
        XCTAssertEqual(Terse.duration(59.6), "1m")      // rounds up into minutes, never "60s"
        XCTAssertEqual(Terse.duration(38 * 60), "38m")
        XCTAssertEqual(Terse.duration(3570), "1h")      // 59.5m rounds to 60m, never "60m"
        XCTAssertEqual(Terse.duration(3600 + 5 * 60), "1h 5m")
        XCTAssertEqual(Terse.duration(2 * 3600), "2h")
        XCTAssertEqual(Terse.duration(-90), "2m")       // a sign is the caller's to add
    }
    func testClock() {
        XCTAssertEqual(Terse.clock(252), "4:12")
        XCTAssertEqual(Terse.clock(4.2), "0:05")        // never shows 0:00 while time remains
        XCTAssertEqual(Terse.clock(-3), "0:00")
    }
}
