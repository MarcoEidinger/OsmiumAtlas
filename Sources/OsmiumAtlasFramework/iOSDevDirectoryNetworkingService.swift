
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Logging

/// main API for command-line tool
public final class iOSDevDirectoryNetworkingService: Sendable {
    private let directoryRemoteFilePath: String = "https://raw.githubusercontent.com/daveverwer/iOSDevDirectory/master/blogs.json"

    /// Upper limit of feed requests in flight at the same time.
    ///
    /// Firing hundreds of requests at once makes most of them run into the request timeout, which silently shrinks the result set.
    private let maxConcurrentFeedRequests: Int

    public init(maxConcurrentFeedRequests: Int = 20) {
        self.maxConcurrentFeedRequests = max(1, maxConcurrentFeedRequests)
    }

    /// fetch (networking call) all development blogs, written in English, from iOS Dev Directory
    /// - Returns: all development blogs (written in English) listed in iOS Dev Directory
    public func getEnglishDevelopmentBlogs() async throws -> [Blog] {
        let localizedBlogDirectories = try await getLocalizedBlogDirectories()
        guard let englishBlogDirectory = localizedBlogDirectories.first(where: { $0.language == "en" }) else { return [] }
        guard let devCategory = englishBlogDirectory.categories?.first(where: { $0.slug == "development" }) else { return [] }
        guard let devBlogs = devCategory.sites else { return [] }
        return devBlogs
    }

    /// Performs network calls to blog sites to determine its most recent article from RSS feed
    /// - Parameter blogs: blog entries with no `most_recent_article`
    /// - Returns: subset of `blogs` (as not all blogs may have RSS feed),  subset is ordered by `most_recent_article.published_date` (decending) and entries are guaranteed to have `most_recent_article`
    public func blogsWithMostRecentArticle(for blogs: [Blog]) async throws -> [Blog] {
        let startDate = Date()
        let blogsWithMostRecentArticle = await fetchBlogsWithRssFeedItem(for: blogs)
        let endDate = Date()
        let differenceInSeconds = Int(endDate.timeIntervalSince(startDate))
        Logger.shared.debug("Performance: \(differenceInSeconds) seconds")

        return blogsWithMostRecentArticle.sorted { lhs, rhs in
            (lhs.most_recent_article?.published_date ?? .distantPast) > (rhs.most_recent_article?.published_date ?? .distantPast)
        }
    }

    func getLocalizedBlogDirectories() async throws -> [LocalizedBlogDirectory] {
        guard let url = URL(string: directoryRemoteFilePath) else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let httpResponse = response as? HTTPURLResponse, !(200 ..< 300).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse, userInfo: [NSLocalizedDescriptionKey: "iOS Dev Directory responded with HTTP status \(httpResponse.statusCode)"])
        }
        return try JSONDecoder().decode([LocalizedBlogDirectory].self, from: data)
    }

    /// Perform network calls to blog site to retrieve RSS feed and most recent article
    ///
    /// At most `maxConcurrentFeedRequests` requests are in flight at the same time.
    /// - Parameter blogs: blog entries with no `most_recent_article`
    /// - Returns: subset of `blogs` and  subset entries are guaranteed to have `most_recent_article`
    func fetchBlogsWithRssFeedItem(for blogs: [Blog]) async -> [Blog] {
        let limit = maxConcurrentFeedRequests
        return await withTaskGroup(of: Blog.self, returning: [Blog].self) { group in
            var pending = blogs.makeIterator()

            func addNextTask() {
                guard let blog = pending.next() else { return }
                group.addTask {
                    let checkedBlog = await blog.fetchLatestPostDateFromRss()
                    Logger.shared.debug("\(blog.title) checked for timestamp")
                    return checkedBlog
                }
            }

            for _ in 0 ..< limit {
                addNextTask()
            }

            var blogsWithRssFeedItem: [Blog] = []
            while let checkedBlog = await group.next() {
                if checkedBlog.most_recent_article?.published_date != nil {
                    blogsWithRssFeedItem.append(checkedBlog)
                }
                addNextTask() // keep the window full
            }
            Logger.shared.debug("All blogs checked for timestamp")
            return blogsWithRssFeedItem
        }
    }
}
