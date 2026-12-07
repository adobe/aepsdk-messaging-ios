import SwiftUI
import UIKit
import UserNotifications
import UserNotificationsUI

final class NotificationViewController: UIViewController, UNNotificationContentExtension {

    func didReceive(_ notification: UNNotification) {
        let content = notification.request.content
        let payload = PocPayload(userInfo: content.userInfo)

        func render(_ image: UIImage?) {
            switch content.categoryIdentifier {
            case PocIds.timerCategory:
                // the service extension stores an absolute expiry; without it the delivery date is the start
                let stored = content.userInfo[PocIds.expiryKey] as? Double
                let expiry = stored.map { Date(timeIntervalSince1970: $0) }
                    ?? payload.timer?.expiry(from: notification.date) ?? Date()
                let expired = (content.userInfo[PocIds.expiredKey] as? Bool) ?? false
                host(TimerView(title: content.title, message: content.body, expiry: expiry, expired: expired, image: image,
                               fitImage: payload.fitImage, colorHex: payload.timer?.colorHex, size: payload.timer?.size,
                               inBody: payload.timer?.inBody ?? false),
                     height: expired || image == nil ? 110 : 230)
            default:
                host(ImageOnlyView(image: image, fit: payload.fitImage), height: 220)
            }
        }

        if let image = loadImage(from: content) {
            render(image)
        } else if let url = payload.mediaURL, url.scheme == "https" {
            // no attachment (the service extension did not run): fetch the image here
            URLSession.shared.dataTask(with: url) { data, _, _ in
                let image = data.flatMap { UIImage(data: $0) }
                DispatchQueue.main.async { render(image) }
            }.resume()
        } else {
            render(nil)
        }
    }

    private func host<V: View>(_ view: V, height: CGFloat) {
        let controller = UIHostingController(rootView: view)
        addChild(controller)
        controller.view.frame = self.view.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(controller.view)
        controller.didMove(toParent: self)
        preferredContentSize = CGSize(width: self.view.bounds.width, height: height)
    }

    private func loadImage(from content: UNNotificationContent) -> UIImage? {
        guard let attachment = content.attachments.first else { return nil }
        guard attachment.url.startAccessingSecurityScopedResource() else { return nil }
        defer { attachment.url.stopAccessingSecurityScopedResource() }
        return UIImage(contentsOfFile: attachment.url.path)
    }
}

struct TimerView: View {
    let title: String
    let message: String
    let expiry: Date
    let expired: Bool
    let image: UIImage?
    var fitImage: Bool = false
    var colorHex: String? = nil
    var size: CGFloat? = nil
    var inBody: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if !expired && !inBody { timerText }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(message).font(.subheadline)
                Spacer()
                if !expired && inBody { timerText }
            }
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: fitImage ? .fit : .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: 130)
                    .clipped()
                    .cornerRadius(8)
            }
        }
        .padding(12)
    }
}

extension TimerView {
    // system-driven count-down, stops at 0:00 instead of going negative
    var timerText: some View {
        Text(timerInterval: Date.now...max(expiry, Date.now), countsDown: true)
            .font(.system(size: size ?? 17, weight: .bold).monospacedDigit())
            .foregroundColor(colorHex.flatMap(Color.init(hex:)) ?? .primary)
            .multilineTextAlignment(.trailing)
    }
}

struct ImageOnlyView: View {
    let image: UIImage?
    var fit: Bool = false

    var body: some View {
        if let image {
            // center_crop maps to fill, fit_center maps to fit
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: fit ? .fit : .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(white: 0.96))
                .clipped()
        } else {
            Color.gray
        }
    }
}

extension Color {
    init?(hex: String) {
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
