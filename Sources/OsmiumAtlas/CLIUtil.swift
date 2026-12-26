import Foundation
import Logging
import OsmiumAtlasFramework

struct CLIUtil {
    func getSitesAndStats() async throws -> SitesAndStats {
        let service = iOSDevDirectoryNetworkingService()

        let blogs = try await service.getEnglishDevelopmentBlogs()
        Logger.shared.info("English dev blogs: \(blogs.count)")

        let blogsWithMostRecentArticle = try await service.blogsWithMostRecentArticle(for: blogs)
        Logger.shared.info("English dev blogs with most recent article: \(blogsWithMostRecentArticle.count)")

        // blogs without feed can not be checked, all other blogs are the population the stats refer to
        let checkedBlogs = blogs.filter { $0.feed_url != nil }.count
        let result = SitesAndStats(sites: blogsWithMostRecentArticle,
                                   stats: SitesStats(sites: blogsWithMostRecentArticle, totalSites: checkedBlogs))

        return result
    }
}
