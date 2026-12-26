import FeedKit
import Foundation
import Logging

extension Blog {
    /// performs network call to retrieve Atom/RSS/JSON feed, parses it and returns original object with `most_recent_article` (if available)
    func fetchLatestPostDateFromRss() async -> Blog {
        var blog = self
        guard let feedUrl = blog.feed_url, let feedURL = URL(string: feedUrl) else { return blog }
        let feed: Feed
        do {
            feed = try await Feed(url: feedURL)
        } catch {
            Logger.shared.error("Error \(error.localizedDescription) for trying to determine last post date for blog \(blog.title)")
            return blog
        }
        // items without a date or dated in the future are already excluded by `latestItem`
        let items = feed.items
        guard let latest = items.latestItem() else {
            if items.isEmpty {
                Logger.shared.warning("Feed of blog \(blog.title) has no items, no most recent article can be determined")
            } else {
                Logger.shared.warning("Feed of blog \(blog.title) has \(items.count) items but none with a usable publication date (missing, empty or in the future), no most recent article can be determined")
            }
            return blog
        }
        blog.most_recent_article = Article(feedItem: latest)
        return blog
    }
}
