import Foundation
import SwiftyBeaver

public enum LogDestination: Sendable {
    case console
    case defaultFile
    case file(URL)
}

public struct BeaverLogger {
    private(set) var logLevel: LogLevel

    private(set) var log: SwiftyBeaver.Type

    internal init(into destination: LogDestination = .console,
                  verbose: Bool,
                  format: String)
    {
        logLevel = verbose ? .debug : .warning

        log = SwiftyBeaver.self

        log.addDestination(make(destination, format: format))
    }

    func make(_ destination: LogDestination, format: String) -> BaseDestination {
        let createdDestination: BaseDestination
        switch destination {
        case .defaultFile:
            createdDestination = FileDestination(logFileURL: URL(fileURLWithPath: "/tmp/iosdevdirectory.log"))
        case let .file(url):
            createdDestination = FileDestination(logFileURL: url)
        default:
            createdDestination = ConsoleDestination()
        }

        createdDestination.format = format

        return createdDestination
    }

    public static func create(verbose: Bool,
                              logDestination: LogDestination = .defaultFile,
                              format: String = "$DHH:mm:ss.SSS$d $C$L$c $N.$F:$l - $M") -> Logging
    {
        BeaverLogger(into: logDestination, verbose: verbose, format: format)
    }
}

extension BeaverLogger: Logging {
    public func error(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        guard logLevel >= .error else { return }
        log.error(message, file: file, function: function, line: line)
    }

    public func warning(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        guard logLevel >= .warning else { return }
        log.warning(message, file: file, function: function, line: line)
    }

    public func info(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        guard logLevel >= .info else { return }
        log.info(message, file: file, function: function, line: line)
    }

    public func debug(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        guard logLevel >= .debug else { return }
        log.debug(message, file: file, function: function, line: line)
    }

    public func reset() {
        log.removeAllDestinations()
    }

    public func flush() {
        // SwiftyBeaver writes asynchronously, give it the chance to finish before the process exits
        _ = log.flush(secondTimeout: 3)
    }
}

/// A log level can be used to make logging conditional, e.g. only errors with log level `error` but log infos, warning and errors with log level `info`
public enum LogLevel: Comparable, Sendable {
    /// error
    case error
    /// warning
    case warning
    /// info
    case info
    /// debug
    case debug
}

/// common interface for Loggers
public protocol Logging: Sendable {
    /// log an error
    /// - Parameters:
    ///   - message: to be logged
    ///   - file: in which the message occurred
    ///   - function: in wich the message occurred
    ///   - line: line number in which the message occurred
    /// - Parameter message: to be logged
    func error(_ message: String, _ file: String, _ function: String, _ line: Int)

    /// log a warning
    /// - Parameters:
    ///   - message: to be logged
    ///   - file: in which the message occurred
    ///   - function: in wich the message occurred
    ///   - line: line number in which the message occurred
    func warning(_ message: String, _ file: String, _ function: String, _ line: Int)

    /// log an info
    /// - Parameters:
    ///   - message: to be logged
    ///   - file: in which the message occurred
    ///   - function: in wich the message occurred
    ///   - line: line number in which the message occurred
    func info(_ message: String, _ file: String, _ function: String, _ line: Int)

    /// log debugging-related info
    /// - Parameters:
    ///   - message: to be logged
    ///   - file: in which the message occurred
    ///   - function: in wich the message occurred
    ///   - line: line number in which the message occurred
    func debug(_ message: String, _ file: String, _ function: String, _ line: Int)

    func reset()

    /// block until pending log messages are written (call before the process exits)
    func flush()
}

/// :nodoc:
public extension Logging {
    /// :nodoc:
    func error(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        error(message, file, function, line)
    }

    /// :nodoc:
    func warning(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        warning(message, file, function, line)
    }

    /// :nodoc:
    func info(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        info(message, file, function, line)
    }

    /// :nodoc:
    func debug(_ message: String, _ file: String = #file, _ function: String = #function, _ line: Int = #line) {
        debug(message, file, function, line)
    }

    func reset() {}

    func flush() {}
}

/// :nodoc:
public enum Logger {
    /// singleton to access logger, safe to read and replace from any task or thread
    public static var shared: Logging {
        get { storage.value }
        set { storage.value = newValue }
    }

    private static let storage = LoggerStorage()
}

/// Lock-protected holder of the shared logger.
///
/// `@unchecked Sendable` is justified: the only mutable state (`_value`) is accessed exclusively while holding `lock`.
private final class LoggerStorage: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: Logging = NoLogger()

    var value: Logging {
        get { lock.lock(); defer { lock.unlock() }; return _value }
        set { lock.lock(); defer { lock.unlock() }; _value = newValue }
    }
}
