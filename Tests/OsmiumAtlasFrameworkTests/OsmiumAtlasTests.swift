import Logging
@testable import OsmiumAtlasFramework
import XCTest

/// Tests hitting the real iOS Dev Directory / blogs. They are flaky by nature (network, third parties) and therefore opt-in:
/// `OSMIUM_LIVE_TESTS=1 swift test`
final class OsmiumAtlasLiveTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["OSMIUM_LIVE_TESTS"] != nil, "live network tests are opt-in")
    }

    func testGetEnglishDevelopmentBlogs() async throws {
        let sut = iOSDevDirectoryNetworkingService()
        let blogs = try await sut.getEnglishDevelopmentBlogs()
        XCTAssertTrue(blogs.count > 500)
    }

    func testDetermineLatestPosts() async throws {
        let sut = iOSDevDirectoryNetworkingService()
        let blog = Blog(title: "SwiftyTech", author: "Marco Eidinger", site_url: "https://blog.eidinger.info/", feed_url: "https://blog.eidinger.info/rss.xml", most_recent_article: nil)
        let blogsWithMostRecentArticle = try await sut.blogsWithMostRecentArticle(for: [blog])
        XCTAssertEqual(blogsWithMostRecentArticle.count, 1)
        XCTAssertNotNil(blogsWithMostRecentArticle[0].most_recent_article?.published_date)
    }
}

/// `@unchecked Sendable` is justified: all mutable state is accessed while holding `lock`.
final class LogCapture: Logging, @unchecked Sendable {
    private let lock = NSLock()
    private var _warnings: [String] = []
    private var _errors: [String] = []
    var warnings: [String] { lock.lock(); defer { lock.unlock() }; return _warnings }
    var errors: [String] { lock.lock(); defer { lock.unlock() }; return _errors }
    func error(_ message: String, _: String, _: String, _: Int) { lock.lock(); _errors.append(message); lock.unlock() }
    func warning(_ message: String, _: String, _: String, _: Int) { lock.lock(); _warnings.append(message); lock.unlock() }
    func info(_: String, _: String, _: String, _: Int) {}
    func debug(_: String, _: String, _: String, _: Int) {}
}

// MARK: - Logger.shared

final class LoggerSharedConcurrencyTests: XCTestCase {
    /// Smoke/regression test: `Logger.shared` is read and replaced from many threads at once and no message may get lost.
    ///
    /// Note: the real guard against data races is the compiler (Swift 6 language mode, `Logging: Sendable`) plus the lock
    /// in `Logger`. This test is not a reliable race detector: in a mutation check (lock removed) neither a plain run nor
    /// `swift test --sanitize=thread` flagged the race, since copying a `Logging` existential is not visible to TSan.
    func testConcurrentReadsAndWritesOfSharedLogger() {
        let previous = Logger.shared
        defer { Logger.shared = previous }
        let capture = LogCapture()
        Logger.shared = capture

        // `concurrentPerform` runs the iterations on multiple threads in parallel
        let workers = 16
        let iterationsPerWorker = 2000
        DispatchQueue.concurrentPerform(iterations: workers) { worker in
            for i in 0 ..< iterationsPerWorker {
                if worker.isMultiple(of: 2) {
                    Logger.shared = capture // writer
                } else if i.isMultiple(of: 100) {
                    Logger.shared.warning("message") // reader
                } else {
                    _ = Logger.shared // reader
                }
            }
        }

        XCTAssertEqual(capture.warnings.count, workers / 2 * (iterationsPerWorker / 100), "every message must reach the logger")
    }
}

// MARK: - helpers

private let now = Date(timeIntervalSince1970: 1_800_000_000) // fixed "today"

private func daysAgo(_ days: Double) -> Date {
    now.addingTimeInterval(-days * 86400)
}

private func blog(title: String = "b", lastPost: Date?) -> Blog {
    Blog(title: title, author: "a", site_url: nil, feed_url: nil,
         most_recent_article: lastPost.map { Article(title: "t", url: nil, publishedDate: $0) })
}

// MARK: - stats

final class SitesStatsTests: XCTestCase {
    func testActivityWindows() {
        let sites = [
            blog(lastPost: daysAgo(10)),
            blog(lastPost: daysAgo(29.9)), // just inside 30d
            blog(lastPost: daysAgo(30.1)), // just outside 30d, inside 60d
            blog(lastPost: daysAgo(45)),
            blog(lastPost: daysAgo(89)),
            blog(lastPost: daysAgo(200)),
        ]
        let stats = SitesStats(sites: sites, now: now)
        XCTAssertEqual(stats.sites_total, 6)
        XCTAssertEqual(stats.sites_with_article, 6)
        XCTAssertEqual(stats.sites_active_30d, 2)
        XCTAssertEqual(stats.sites_active_60d, 4)
        XCTAssertEqual(stats.sites_active_90d, 5)
        XCTAssertEqual(stats.sites_active_30d_in_percentage, 33)
        XCTAssertEqual(stats.sites_active_60d_in_percentage, 67)
        XCTAssertEqual(stats.sites_active_90d_in_percentage, 83)
    }

    func testPercentagesUseNumberOfCheckedSitesAsDenominator() {
        // 2 sites with article, but 8 blogs were checked (6 unreachable) => the unreachable ones count as inactive
        let stats = SitesStats(sites: [blog(lastPost: daysAgo(1)), blog(lastPost: daysAgo(2))], totalSites: 8, now: now)
        XCTAssertEqual(stats.sites_total, 8)
        XCTAssertEqual(stats.sites_with_article, 2)
        XCTAssertEqual(stats.sites_active_30d, 2)
        XCTAssertEqual(stats.sites_active_30d_in_percentage, 25)
    }

    func testTotalNeverSmallerThanSitesWithArticle() {
        let stats = SitesStats(sites: [blog(lastPost: daysAgo(1)), blog(lastPost: daysAgo(2))], totalSites: 1, now: now)
        XCTAssertEqual(stats.sites_total, 2)
        XCTAssertEqual(stats.sites_active_30d_in_percentage, 100)
    }

    func testNoSitesYieldsZeroPercentNotNaN() throws {
        let stats = SitesStats(sites: [], now: now)
        XCTAssertEqual(stats.sites_total, 0)
        XCTAssertEqual(stats.sites_active_30d_in_percentage, 0)
        XCTAssertEqual(stats.sites_active_60d_in_percentage, 0)
        XCTAssertEqual(stats.sites_active_90d_in_percentage, 0)
        XCTAssertNoThrow(try SitesAndStats(sites: [], stats: stats).asJson())
    }

    func testNoSitesButCheckedBlogs() {
        let stats = SitesStats(sites: [], totalSites: 5, now: now)
        XCTAssertEqual(stats.sites_total, 5)
        XCTAssertEqual(stats.sites_active_90d_in_percentage, 0)
    }

    func testSitesWithoutDateAreNotActive() {
        let stats = SitesStats(sites: [blog(lastPost: nil), blog(lastPost: daysAgo(1))], now: now)
        XCTAssertEqual(stats.sites_active_30d, 1)
        XCTAssertEqual(stats.sites_active_30d_in_percentage, 50)
    }

    func testRoundingIsHalfAwayFromZero() {
        XCTAssertEqual(SitesStats.percentage(1, of: 8), 13) // 12.5
        XCTAssertEqual(SitesStats.percentage(1, of: 3), 33)
        XCTAssertEqual(SitesStats.percentage(2, of: 3), 67)
    }
}

// MARK: - JSON output

final class JsonOutputTests: XCTestCase {
    func testDateIsFormattedInUTCAndPosixLocale() throws {
        // 2026-12-01 00:30 UTC must never turn into 11/30 because of the machine's time zone
        let date = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-01T00:30:00Z"))
        let sites = [blog(lastPost: date)]
        let json = try SitesAndStats(sites: sites, stats: SitesStats(sites: sites, now: date)).asJson()
        XCTAssertTrue(json.contains("\"published_date\" : \"12/01/2026\""), json)
    }

    func testOutputIsDeterministic() throws {
        let sites = [blog(lastPost: daysAgo(3))]
        let sut = SitesAndStats(sites: sites, stats: SitesStats(sites: sites, now: now))
        let first = try sut.asJson()
        for _ in 0 ..< 10 {
            XCTAssertEqual(try sut.asJson(), first)
        }
    }
}

// MARK: - latest item selection

final class LatestItemTests: XCTestCase {
    private func article(_ title: String, _ date: Date?) -> Article {
        Article(title: title, url: nil, publishedDate: date)
    }

    func testPicksNewestRegardlessOfFeedOrder() {
        let items: [FeedItem] = [article("old", daysAgo(100)), article("new", daysAgo(1)), article("mid", daysAgo(50))]
        XCTAssertEqual(items.latestItem(notAfter: now)?.title, "new")
    }

    func testUndatedItemDoesNotWin() {
        let items: [FeedItem] = [article("real", daysAgo(5)), article("undated", nil)]
        XCTAssertEqual(items.latestItem(notAfter: now)?.title, "real")
    }

    func testFutureItemDoesNotHideLatestPublishedItem() {
        let items: [FeedItem] = [article("real", daysAgo(5)), article("scheduled", now.addingTimeInterval(86400 * 30))]
        XCTAssertEqual(items.latestItem(notAfter: now)?.title, "real")
    }

    func testNoUsableItem() {
        XCTAssertNil(([] as [FeedItem]).latestItem(notAfter: now))
        XCTAssertNil(([article("undated", nil), article("future", now.addingTimeInterval(60))] as [FeedItem]).latestItem(notAfter: now))
    }
}

// MARK: - feed formats (offline, fixtures are served via file:// URLs)

final class FeedFormatTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("osmium-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func feedBlog(_ name: String, _ content: String) throws -> Blog {
        let url = directory.appendingPathComponent(name)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return Blog(title: name, author: "a", site_url: nil, feed_url: url.absoluteString, most_recent_article: nil)
    }

    private func rss(_ items: String) -> String {
        "<?xml version=\"1.0\"?><rss version=\"2.0\" xmlns:dc=\"http://purl.org/dc/elements/1.1/\"><channel><title>t</title><link>http://x</link><description>d</description>\(items)</channel></rss>"
    }

    private func atom(_ entries: String) -> String {
        "<?xml version=\"1.0\"?><feed xmlns=\"http://www.w3.org/2005/Atom\"><title>t</title><id>x</id><updated>2020-01-01T00:00:00Z</updated>\(entries)</feed>"
    }

    func testRssNewestFirstOrOldestFirst() async throws {
        let items = "<item><title>old</title><pubDate>Mon, 01 Jan 2024 10:00:00 GMT</pubDate></item><item><title>new</title><pubDate>Mon, 01 Dec 2025 10:00:00 GMT</pubDate></item>"
        let result = try await feedBlog("a.xml", rss(items)).fetchLatestPostDateFromRss()
        XCTAssertEqual(result.most_recent_article?.title, "new")
    }

    func testRssUndatedItemIsIgnored() async throws {
        let items = "<item><title>real</title><pubDate>Mon, 01 Dec 2025 10:00:00 GMT</pubDate></item><item><title>undated</title></item>"
        let result = try await feedBlog("b.xml", rss(items)).fetchLatestPostDateFromRss()
        XCTAssertEqual(result.most_recent_article?.title, "real")
    }

    func testRssScheduledItemIsIgnored() async throws {
        let items = "<item><title>real</title><pubDate>Mon, 01 Dec 2025 10:00:00 GMT</pubDate></item><item><title>scheduled</title><pubDate>Fri, 01 Jan 2100 10:00:00 GMT</pubDate></item>"
        let result = try await feedBlog("c.xml", rss(items)).fetchLatestPostDateFromRss()
        XCTAssertEqual(result.most_recent_article?.title, "real")
    }

    func testRssDublinCoreDateFallback() async throws {
        let items = "<item><title>dc</title><dc:date>2025-12-01T10:00:00Z</dc:date></item>"
        let result = try await feedBlog("d.xml", rss(items)).fetchLatestPostDateFromRss()
        XCTAssertEqual(result.most_recent_article?.title, "dc")
        XCTAssertNotNil(result.most_recent_article?.published_date)
    }

    func testAtomWithOnlyUpdated() async throws {
        let entry = "<entry><title>e</title><id>urn:1</id><updated>2025-12-01T10:00:00Z</updated><link rel=\"alternate\" href=\"https://x/e\"/></entry>"
        let result = try await feedBlog("e.xml", atom(entry)).fetchLatestPostDateFromRss()
        XCTAssertEqual(result.most_recent_article?.title, "e")
        XCTAssertEqual(result.most_recent_article?.url, "https://x/e")
    }

    func testAtomPublishedWinsOverUpdated() async throws {
        let entry = "<entry><title>e</title><id>urn:1</id><updated>2025-12-01T10:00:00Z</updated><published>2025-11-01T10:00:00Z</published></entry>"
        let result = try await feedBlog("f.xml", atom(entry)).fetchLatestPostDateFromRss()
        let expected = try XCTUnwrap(ISO8601DateFormatter().date(from: "2025-11-01T10:00:00Z"))
        XCTAssertEqual(result.most_recent_article?.published_date, expected)
    }

    func testJsonFeedWithOnlyDateModified() async throws {
        let json = "{\"version\":\"https://jsonfeed.org/version/1.1\",\"title\":\"t\",\"items\":[{\"id\":\"1\",\"title\":\"j\",\"url\":\"http://x/1\",\"date_modified\":\"2025-12-01T10:00:00Z\"}]}"
        let result = try await feedBlog("g.json", json).fetchLatestPostDateFromRss()
        XCTAssertEqual(result.most_recent_article?.title, "j")
    }

    func testEmptyAndBrokenFeedsYieldNoArticle() async throws {
        let empty = try await feedBlog("h.xml", rss("")).fetchLatestPostDateFromRss()
        XCTAssertNil(empty.most_recent_article)
        let broken = try await feedBlog("i.xml", "not a feed").fetchLatestPostDateFromRss()
        XCTAssertNil(broken.most_recent_article)
        let noFeedUrl = await Blog(title: "x", author: "a", site_url: nil, feed_url: nil, most_recent_article: nil).fetchLatestPostDateFromRss()
        XCTAssertNil(noFeedUrl.most_recent_article)
    }

    func testAllBlogsAreProcessedAndSortedWithBoundedConcurrency() async throws {
        var blogs: [Blog] = []
        for day in 1 ... 12 {
            let item = "<item><title>post\(day)</title><pubDate>\(String(format: "%02d", day)) Dec 2025 10:00:00 GMT</pubDate></item>"
            blogs.append(try feedBlog("blog\(day).xml", rss(item)))
        }
        blogs.append(try feedBlog("broken.xml", "garbage"))

        for limit in [1, 2, 5, 100] {
            let sut = iOSDevDirectoryNetworkingService(maxConcurrentFeedRequests: limit)
            let result = try await sut.blogsWithMostRecentArticle(for: blogs)
            XCTAssertEqual(result.count, 12, "limit \(limit)")
            XCTAssertEqual(result.first?.most_recent_article?.title, "post12", "limit \(limit)")
            XCTAssertEqual(result.last?.most_recent_article?.title, "post1", "limit \(limit)")
        }
        let none = try await iOSDevDirectoryNetworkingService().blogsWithMostRecentArticle(for: [])
        XCTAssertTrue(none.isEmpty)
    }

    // MARK: feeds without usable article are reported (warning), not silently dropped

    private func warnings(for blog: Blog) async -> [String] {
        let capture = LogCapture()
        let previous = Logger.shared
        Logger.shared = capture
        defer { Logger.shared = previous }
        _ = await blog.fetchLatestPostDateFromRss()
        XCTAssertTrue(capture.errors.isEmpty, "unexpected errors: \(capture.errors)")
        return capture.warnings
    }

    func testWarnsAboutFeedWithoutItems() async throws {
        let warnings = await warnings(for: try feedBlog("w1.xml", rss("")))
        XCTAssertEqual(warnings.count, 1)
        XCTAssertTrue(warnings[0].contains("w1.xml") && warnings[0].contains("no items"), warnings[0])
    }

    func testWarnsAboutFeedWithoutDates() async throws {
        let items = "<item><title>a</title></item><item><title>b</title><pubDate></pubDate></item>"
        let warnings = await warnings(for: try feedBlog("w2.xml", rss(items)))
        XCTAssertEqual(warnings.count, 1)
        XCTAssertTrue(warnings[0].contains("w2.xml") && warnings[0].contains("2 items") && warnings[0].contains("usable publication date"), warnings[0])
    }

    func testWarnsAboutFeedWithOnlyFutureItems() async throws {
        let items = "<item><title>scheduled</title><pubDate>Fri, 01 Jan 2100 10:00:00 GMT</pubDate></item>"
        let warnings = await warnings(for: try feedBlog("w3.xml", rss(items)))
        XCTAssertEqual(warnings.count, 1)
        XCTAssertTrue(warnings[0].contains("usable publication date"), warnings[0])
    }

    func testNoWarningForHealthyFeed() async throws {
        let items = "<item><title>ok</title><pubDate>Mon, 01 Dec 2025 10:00:00 GMT</pubDate></item><item><title>undated</title></item>"
        let warnings = await warnings(for: try feedBlog("w4.xml", rss(items)))
        XCTAssertTrue(warnings.isEmpty, "\(warnings)")
    }
}
