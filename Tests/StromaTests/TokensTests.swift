import AppKit
import XCTest
@testable import Stroma

final class TokensTests: XCTestCase {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Tokens.swift and house.css are what the generator writes from the token file today.
    func testTheGeneratedFilesMatchTheTokenFile() throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["swift", root.appendingPathComponent("tokens/generate.swift").path, "--check"]
        let out = Pipe(); p.standardOutput = out; p.standardError = out
        try p.run(); p.waitUntilExit()
        let text = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        XCTAssertEqual(p.terminationStatus, 0, text)
        XCTAssertTrue(text.contains("tokens; both outputs up to date"), text)
    }

    /// The style reads its sizes and font from the tokens rather than numbers of its own.
    func testTheStyleTakesItsValuesFromTheTokens() {
        let data = try! Data(contentsOf: root.appendingPathComponent("tokens/house.tokens.json"))
        let tree = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        func px(_ group: String, _ name: String) -> CGFloat {
            let t = (tree[group] as! [String: Any])[name] as! [String: Any]
            return CGFloat(((t["$value"] as! [String: Any])["value"] as! NSNumber).doubleValue)
        }
        XCTAssertEqual(Style.bannerHeight, px("size", "banner-height"))
        XCTAssertEqual(Style.bannerPadding, px("size", "padding"))
        XCTAssertEqual(Style.edgeGap, px("size", "edge-gap"))
        XCTAssertEqual(Style.cornerRadius, px("size", "corner-radius"))
        XCTAssertEqual(Style.gaugeSize, NSSize(width: px("size", "gauge-width"), height: px("size", "banner-height")))
        XCTAssertEqual(Style.bannerFont.pointSize, px("type", "size"))
    }
}
