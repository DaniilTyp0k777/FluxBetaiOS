import Foundation

enum Formatters {
    static let time: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    static let weekday: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE")
        return f
    }()

    static let shortDate: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("dd.MM.yy")
        return f
    }()

    static let dayHeader: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("d MMMM")
        return f
    }()

    static let bytes: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }()
}

extension Date {
    var chatListStamp: String {
        let cal = Calendar.current
        if cal.isDateInToday(self) { return Formatters.time.string(from: self) }
        if let days = cal.dateComponents([.day], from: self, to: Date()).day, days < 7 {
            return Formatters.weekday.string(from: self)
        }
        return Formatters.shortDate.string(from: self)
    }

    var bubbleTime: String { Formatters.time.string(from: self) }
}

extension TimeInterval {
    var clock: String {
        let total = Int(self.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var isValidEmail: Bool {
        let parts = split(separator: "@")
        return parts.count == 2 && parts[1].contains(".") && !parts[0].isEmpty && !contains(" ")
    }

    var isValidUsername: Bool {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        return count >= 3 && count <= 32 && unicodeScalars.allSatisfy { allowed.contains($0) && $0.isASCII }
    }
}
