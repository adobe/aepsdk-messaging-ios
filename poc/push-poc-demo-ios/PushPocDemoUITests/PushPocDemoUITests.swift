import XCTest

// Real push flow: the host script (see README in payloads/) injects the push with
// `xcrun simctl push` once this test writes /tmp/ios-shots/ready.txt, then this test
// captures the banner and the expanded notification.
final class PushPocDemoUITests: XCTestCase {

    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private let shotDir = "/tmp/ios-shots"

    override func setUp() {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(atPath: shotDir, withIntermediateDirectories: true)
    }

    private func config() -> (name: String, timerSeconds: Int) {
        let text = (try? String(contentsOfFile: "\(shotDir)/case.txt", encoding: .utf8)) ?? "text_image 0"
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ")
        return (String(parts.first ?? "text_image"), Int(parts.last ?? "0") ?? 0)
    }

    func testPushCapture() {
        let (name, timerSeconds) = config()
        app.launch()
        let allow = springboard.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        XCUIDevice.shared.press(.home)
        sleep(2)
        try? "ready".write(toFile: "\(shotDir)/ready.txt", atomically: true, encoding: .utf8)

        XCTAssertTrue(banner().waitForExistence(timeout: 60), "push banner did not appear")
        sleep(1)
        shot("\(name)_collapsed")
        banner().press(forDuration: 1.5)
        sleep(2)
        shot("\(name)_expanded")

        if timerSeconds > 0 {
            // let the timer run out, then look at what replaced the push
            sleep(UInt32(timerSeconds) + 3)
            shot("\(name)_after_expiry_view")
            springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
            sleep(2)
            if banner().waitForExistence(timeout: 8) {
                shot("\(name)_expired_collapsed")
                banner().press(forDuration: 1.5)
                sleep(2)
                shot("\(name)_expired_expanded")
            }
        }
    }

    private func banner() -> XCUIElement {
        springboard.descendants(matching: .any)["NotificationShortLookView"].firstMatch
    }

    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(shotDir)/\(name).png"))
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
