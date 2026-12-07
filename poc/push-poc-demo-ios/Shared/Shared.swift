import UIKit

enum PocIds {
    static let timerCategory = "poc.timer"
    static let imageOnlyCategory = "poc.imageonly"
    static let timerIdentifier = "poc.timer.notification"
    static let expiryKey = "poc_expiry_epoch"
    static let expiredKey = "poc_expired"
}

enum SampleImage {
    // Generated locally so the demo needs no network or bundled assets
    static func make(label: String, from: UIColor, to: UIColor, size: CGSize = CGSize(width: 720, height: 360)) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let colors = [from.cgColor, to.cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 72),
                .foregroundColor: UIColor.white
            ]
            let text = NSAttributedString(string: label, attributes: attrs)
            let textSize = text.size()
            text.draw(at: CGPoint(x: (size.width - textSize.width) / 2, y: (size.height - textSize.height) / 2))
        }
    }
}

// Payload keys shared with the Android side: adb_media (image url, handled by AEPMessagingNotification)
// and adb_template_properties (JSON string) holding adb_image_scale_type and adb_timer.
struct PocTimerConfig {
    let duration: TimeInterval
    let endTime: TimeInterval
    let colorHex: String?
    let size: CGFloat?
    let inBody: Bool
    let expiredTitle: String?
    let expiredBody: String?

    // end_time wins over duration. A duration counts from the given date, normally the delivery date.
    func expiry(from date: Date) -> Date {
        endTime > 0 ? Date(timeIntervalSince1970: endTime) : date.addingTimeInterval(duration)
    }
}

struct PocPayload {
    static let propsKey = "adb_template_properties"
    static let mediaKey = "adb_media"

    let mediaURL: URL?
    let hasMedia: Bool
    let fitImage: Bool
    let timer: PocTimerConfig?

    init(userInfo: [AnyHashable: Any], now: Date = Date()) {
        mediaURL = (userInfo[PocPayload.mediaKey] as? String).flatMap { URL(string: $0) }
        hasMedia = mediaURL != nil
        var props: [String: Any] = [:]
        if let raw = userInfo[PocPayload.propsKey] as? String,
           let data = raw.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            props = json
        }
        fitImage = (props["adb_image_scale_type"] as? String) == "fit_center"

        if let t = props["adb_timer"] as? [String: Any] {
            let endTime = (t["end_time"] as? NSNumber)?.doubleValue ?? 0
            let duration = (t["duration"] as? NSNumber)?.doubleValue ?? 0
            func text(_ key: String) -> String? { (t[key] as? String).flatMap { $0.isEmpty ? nil : $0 } }
            if endTime > 0 || duration > 0 {
                let size = (t["size"] as? NSNumber).map { min(max(CGFloat($0.doubleValue), 12), 28) }
                timer = PocTimerConfig(duration: duration,
                                       endTime: endTime,
                                       colorHex: text("color")?.replacingOccurrences(of: "#", with: ""),
                                       size: size,
                                       inBody: (t["position"] as? String)?.lowercased() == "body",
                                       expiredTitle: text("expired_title"),
                                       expiredBody: text("expired_body"))
            } else {
                timer = nil
            }
        } else {
            timer = nil
        }
    }
}
