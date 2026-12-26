import Foundation

/// representing the statistics of the sites / blogs with respect to recent activity
public struct SitesStats: Codable, Sendable {
    /// number of blogs that were checked, i.e. blogs with a feed URL. This is the denominator of all percentages.
    ///
    /// Blogs whose feed is unreachable, unparsable or without any dated article count as inactive.
    public var sites_total: Int = 0
    /// number of checked blogs for which a most recent article could be determined (i.e. entries of `SitesAndStats.sites`)
    public var sites_with_article: Int = 0
    public var sites_active_30d: Int = 0
    public var sites_active_60d: Int = 0
    public var sites_active_90d: Int = 0
    public var sites_active_30d_in_percentage: Double = 0
    public var sites_active_60d_in_percentage: Double = 0
    public var sites_active_90d_in_percentage: Double = 0

    /// - Parameters:
    ///   - sites: blogs with a most recent article
    ///   - totalSites: number of blogs that were checked (including the ones without determinable article). Defaults to `sites.count`.
    ///   - now: reference date (injectable for testing)
    public init(sites: [Blog], totalSites: Int? = nil, now: Date = Date()) {
        sites_with_article = sites.count
        sites_total = max(totalSites ?? sites.count, sites.count)
        sites_active_30d = Self.numberOfSitesWithMostRecentArticleWithin(days: 30, sites: sites, now: now)
        sites_active_60d = Self.numberOfSitesWithMostRecentArticleWithin(days: 60, sites: sites, now: now)
        sites_active_90d = Self.numberOfSitesWithMostRecentArticleWithin(days: 90, sites: sites, now: now)
        sites_active_30d_in_percentage = Self.percentage(sites_active_30d, of: sites_total)
        sites_active_60d_in_percentage = Self.percentage(sites_active_60d, of: sites_total)
        sites_active_90d_in_percentage = Self.percentage(sites_active_90d, of: sites_total)
    }

    /// whole-number percentage; `0` (instead of NaN, which cannot be encoded as JSON) if there is nothing to compare against
    static func percentage(_ part: Int, of total: Int) -> Double {
        guard total > 0 else { return 0 }
        return (Double(part) / Double(total) * 100).rounded()
    }

    static func numberOfSitesWithMostRecentArticleWithin(days: Int, sites: [Blog], now: Date) -> Int {
        let fromDate = Calendar.current.date(byAdding: .day, value: -days, to: now) ?? now.addingTimeInterval(-Double(days) * 86400)
        return sites.filter { site in
            guard let date = site.most_recent_article?.published_date else { return false }
            return date >= fromDate
        }.count
    }
}
