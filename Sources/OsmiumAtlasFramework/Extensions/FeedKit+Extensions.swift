import FeedKit
import Foundation

extension Feed {
    /// all items of the feed, independent of the feed format
    var items: [FeedItem] {
        switch self {
        case let .atom(feed): // Atom Syndication Format Feed Model
            return feed.entries ?? []
        case let .rss(feed): // Really Simple Syndication Feed Model
            return feed.channel?.items ?? []
        case let .rdf(feed): // RDF Site Summary Feed Model
            return feed.items ?? []
        case let .json(feed): // JSON Feed Model
            return feed.items ?? []
        }
    }
}

extension Sequence where Element == FeedItem {
    /// The item with the most recent `published_date`, ignoring items without a date or dated after `now`.
    func latestItem(notAfter now: Date = Date()) -> FeedItem? {
        var latest: (item: FeedItem, date: Date)?
        for item in self {
            guard let date = item.published_date, date <= now else { continue }
            if let current = latest, current.date >= date { continue }
            latest = (item, date)
        }
        return latest?.item
    }
}

extension AtomFeedEntry: FeedItem {
    /// prefers the (alternate) link over `id`, as `id` is an identifier and not necessarily a URL
    public var url: String? {
        let alternate = links?.first(where: { $0.attributes?.rel == nil || $0.attributes?.rel == "alternate" })
        return alternate?.attributes?.href ?? id
    }

    /// `atom:published` is optional in Atom, whereas `atom:updated` is mandatory. Fall back to the latter.
    public var published_date: Date? {
        published ?? updated ?? dublinCore?.date
    }
}

extension RSSFeedItem: FeedItem {
    public var url: String? {
        link
    }

    /// `pubDate` with fallback to Dublin Core `dc:date`, which is used by many RSS 1.0 (RDF) and some RSS 2.0 feeds
    public var published_date: Date? {
        pubDate ?? dublinCore?.date
    }
}

extension JSONFeedItem: FeedItem {
    public var published_date: Date? {
        datePublished ?? dateModified
    }
}
