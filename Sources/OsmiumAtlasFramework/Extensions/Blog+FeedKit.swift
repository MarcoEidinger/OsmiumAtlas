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
        guard let latest = feed.latestItem() else {
            Logger.shared.debug("No dated, already published item found in feed of blog \(blog.title)")
            return blog
        }
        blog.most_recent_article = Article(feedItem: latest)
        return blog
    }
}
