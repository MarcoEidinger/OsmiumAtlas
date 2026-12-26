import FeedKit
import Foundation

extension Feed {
    /// The most recently published item of the feed (feeds are not guaranteed to be sorted newest first)
    var latestItem: FeedItem? {
        let today = Date()
        switch self {
        case let .atom(feed): // Atom Syndication Format Feed Model
            return (feed.entries ?? []).max { $0.published ?? today < $1.published ?? today }
        case let .rss(feed): // Really Simple Syndication Feed Model
            return (feed.channel?.items ?? []).max { $0.pubDate ?? today < $1.pubDate ?? today }
        case let .rdf(feed): // RDF Site Summary Feed Model
            return (feed.items ?? []).max { $0.pubDate ?? today < $1.pubDate ?? today }
        case let .json(feed): // JSON Feed Model
            return (feed.items ?? []).max { $0.datePublished ?? today < $1.datePublished ?? today }
        }
    }
}

extension AtomFeedEntry: FeedItem {
    public var url: String? {
        id
    }

    public var published_date: Date? {
        published
    }
}

extension RSSFeedItem: FeedItem {
    public var url: String? {
        link
    }

    public var published_date: Date? {
        pubDate
    }
}

extension JSONFeedItem: FeedItem {
    public var published_date: Date? {
        datePublished
    }
}
