import UserNotifications

// Turns an AEP-style push payload into the rendering the content extension expects.
// Media download and attachment reuse the repo's AEPMessagingNotification helper.
final class NotificationService: UNNotificationServiceExtension {

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        let payload = PocPayload(userInfo: content.userInfo)
        let hasText = !(content.title.isEmpty && content.subtitle.isEmpty && content.body.isEmpty)

        if !hasText {
            // iOS drops a notification with no title, subtitle or body, so keep an invisible character
            content.body = "\u{200B}"
        }

        if let timer = payload.timer {
            let expiryDate = timer.expiry(from: Date())
            content.categoryIdentifier = PocIds.timerCategory
            var info = content.userInfo
            info[PocIds.expiryKey] = expiryDate.timeIntervalSince1970
            content.userInfo = info
            scheduleExpired(for: request, content: content, timer: timer, expiryDate: expiryDate)
        } else if payload.hasMedia && !hasText {
            content.categoryIdentifier = PocIds.imageOnlyCategory
        }

        MessagingNotificationHelper.processNotificationRequest(with: content, contentHandler: contentHandler)
    }

    // A local notification with the same identifier replaces the delivered push at expiry.
    private func scheduleExpired(for request: UNNotificationRequest,
                                 content: UNNotificationContent,
                                 timer: PocTimerConfig,
                                 expiryDate: Date) {
        let expired = UNMutableNotificationContent()
        expired.title = timer.expiredTitle ?? content.title
        expired.body = timer.expiredBody ?? content.body
        expired.categoryIdentifier = PocIds.timerCategory
        expired.userInfo = [PocIds.expiryKey: expiryDate.timeIntervalSince1970, PocIds.expiredKey: true]
        let seconds = max(1, expiryDate.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: request.identifier, content: expired, trigger: trigger)
        )
    }
}
