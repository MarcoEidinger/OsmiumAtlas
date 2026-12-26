import ArgumentParser

@main
struct MainCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "iosdevdirectory",
        subcommands: [iOSDevDirectoryEnglishDevBlogs.self],
        // Selected automatically if no subcommand is given on the command line.
        defaultSubcommand: iOSDevDirectoryEnglishDevBlogs.self
    )
}
