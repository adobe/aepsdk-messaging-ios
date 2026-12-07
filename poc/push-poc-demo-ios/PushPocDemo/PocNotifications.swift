import UIKit
import UserNotifications

enum PocNotifications {

    // MARK: Timer

    static func postTimer(seconds: Int) {
        let expiry = Date().addingTimeInterval(TimeInterval(seconds))

        let content = UNMutableNotificationContent()
        content.title = "Flash sale"
        content.body = "Offer ends soon, tap to view"
        content.categoryIdentifier = PocIds.timerCategory
        content.userInfo = [PocIds.expiryKey: expiry.timeIntervalSince1970]
        content.attachments = attachment(label: "Flash sale", from: .systemRed, to: .systemOrange).map { [$0] } ?? []

        // immediate delivery, then a replacement under the same identifier at expiry
        let center = UNUserNotificationCenter.current()
        center.add(UNNotificationRequest(identifier: PocIds.timerIdentifier, content: content, trigger: nil)) { _ in
            scheduleExpiredReplacement(seconds: seconds, expiry: expiry)
        }
    }

    private static func scheduleExpiredReplacement(seconds: Int, expiry: Date) {
        let expired = UNMutableNotificationContent()
        expired.title = "Flash sale"
        expired.body = "This offer has expired"
        expired.categoryIdentifier = PocIds.timerCategory
        expired.userInfo = [PocIds.expiryKey: expiry.timeIntervalSince1970, PocIds.expiredKey: true]
        expired.attachments = attachment(label: "Expired", from: .darkGray, to: .lightGray).map { [$0] } ?? []

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: PocIds.timerIdentifier, content: expired, trigger: trigger)
        )
    }

    // MARK: Image only

    // Option A: attachment only, no title and no body, no custom UI
    static func postImageOnlyAttachment() {
        let content = UNMutableNotificationContent()
        // iOS drops a notification with no title, subtitle or body, even with an attachment,
        // so an invisible zero-width space is the minimum text that still gets delivered
        content.body = "\u{200B}"
        content.attachments = attachment(label: "Option A", from: .systemBlue, to: .systemTeal).map { [$0] } ?? []
        post(content, id: "poc.image.a")
    }

    // Option B: same payload shape, but a category routes it to the content extension that shows only the image
    static func postImageOnlyExtension() {
        let content = UNMutableNotificationContent()
        content.categoryIdentifier = PocIds.imageOnlyCategory
        content.body = "\u{200B}"
        content.attachments = attachment(label: "Option B", from: .systemGreen, to: .systemMint).map { [$0] } ?? []
        post(content, id: "poc.image.b")
    }

    // MARK: Helpers

    static func summary(_ completion: @escaping (String) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            center.getPendingNotificationRequests { pending in
                let ids = delivered.map { $0.request.identifier }.joined(separator: ",")
                completion("delivered: [\(ids)] pending: \(pending.count)")
            }
        }
    }

    private static func post(_ content: UNMutableNotificationContent, id: String) {
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    private static func attachment(label: String, from: UIColor, to: UIColor) -> UNNotificationAttachment? {
        guard let data = SampleImage.make(label: label, from: from, to: to).pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("poc-\(UUID().uuidString).png")
        do {
            try data.write(to: url)
            return try UNNotificationAttachment(identifier: "poc-image", url: url, options: nil)
        } catch {
            return nil
        }
    }
}
