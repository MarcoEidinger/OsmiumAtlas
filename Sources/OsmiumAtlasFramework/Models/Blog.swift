import Foundation

/// representing a blog / site listed in iOS Dev Directory (https://raw.githubusercontent.com/daveverwer/iOSDevDirectory/master/blogs.json)
public struct Blog: Codable, Sendable {
    public var title: String
    public var author: String
    public var site_url: String?
    public var feed_url: String?
    public var twitter_url: String?
    public var most_recent_article: Article? // introduced by OsmiumAtlas and is not known to iOS Dev Directory
}

extension Blog: Identifiable {
    public var id: String {
        "\(title)\(author)"
    }
}

extension Blog {
    static var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        // output must not depend on the machine's locale (e.g. non-Gregorian calendars) or time zone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "MM/dd/yyyy"
        return formatter
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .formatted(Blog.dateFormatter)
        return encoder
    }
}
