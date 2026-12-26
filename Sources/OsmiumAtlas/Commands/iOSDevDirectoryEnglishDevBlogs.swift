import ArgumentParser
import Foundation
import Logging
import OsmiumAtlasFramework

struct iOSDevDirectoryEnglishDevBlogs: AsyncParsableCommand {
    static var configuration = CommandConfiguration(
        commandName: "check-en-dev"
    )

    @Flag(help: "Debug/Verbose logging")
    var debug = false

    mutating func run() async throws {
        Logger.shared = BeaverLogger.create(verbose: debug, logDestination: .defaultFile)
        defer { Logger.shared.flush() }
        do {
            let result = try await CLIUtil().getSitesAndStats()
            print(try result.asJson())
        } catch {
            Logger.shared.error(error.localizedDescription)
            // rethrow: ArgumentParser reports the error on stderr and exits with a non-zero status,
            // so that `iosdevdirectory > latestBlogs.json` does not look like a success with an empty file
            throw error
        }
    }
}
