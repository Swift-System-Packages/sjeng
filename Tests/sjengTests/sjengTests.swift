import XCTest
import Foundation

/// Runs the `sjeng` executable and talks to it over the xboard protocol,
/// the way a chess GUI does.
final class sjengTests: XCTestCase {

    /// A coordinate move or a crazyhouse drop, as sjeng prints after "move ".
    static let movePattern = #"^move ([a-h][1-8][a-h][1-8][qrbn]?|[PNBRQ]@[a-h][1-8])$"#

    func testPlaysOpeningMoveAsWhite() throws {
        let engine = try Engine()
        engine.send("xboard", "new", "sd 2", "go")
        try engine.waitForLine(matching: Self.movePattern)
        try engine.quit()
    }

    func testAnswersHumanMove() throws {
        let engine = try Engine()
        engine.send("xboard", "confirm_moves", "new", "sd 2", "e2e4")
        try engine.waitForLine(matching: #"^Legal move: e2e4$"#)
        try engine.waitForLine(matching: Self.movePattern)
        try engine.quit()
    }

    func testRejectsIllegalMove() throws {
        let engine = try Engine()
        engine.send("xboard", "new", "force", "e2e5")
        try engine.waitForLine(matching: #"^Illegal move: e2e5$"#)
        try engine.quit()
    }

    func testPlaysVariants() throws {
        for variant in ["crazyhouse", "suicide", "losers"] {
            let engine = try Engine()
            engine.send("xboard", "new", "variant \(variant)", "sd 2", "go")
            try engine.waitForLine(matching: Self.movePattern)
            try engine.quit()
        }
    }

    /// "?" must interrupt a search that would otherwise run far longer
    /// than the timeout.
    func testMoveNowInterruptsSearch() throws {
        let engine = try Engine()
        engine.send("xboard", "new", "sd 40", "st 600000", "go")
        try engine.waitForLine(matching: #"^Time for move"#)
        Thread.sleep(forTimeInterval: 1)
        engine.sendRaw("?")
        try engine.waitForLine(matching: Self.movePattern, timeout: 10)
        try engine.quit()
    }

    func testQuitExitsCleanly() throws {
        let engine = try Engine()
        engine.send("xboard", "new")
        try engine.quit()
        XCTAssertEqual(engine.process.terminationStatus, 0)
    }
}

// MARK: - Engine

/// A running `sjeng` process with line-buffered output.
private final class Engine {

    let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private let directory: URL
    private let condition = NSCondition()
    private var lines = [String]()
    private var partial = ""
    private var nextLine = 0

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("sjeng-tests-\(UUID().uuidString)")
        // sjeng creates its learning files in the working directory.
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        process.executableURL = productsDirectory.appendingPathComponent("sjeng")
        process.currentDirectoryURL = directory
        process.standardInput = input
        process.standardOutput = output
        process.standardError = output
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            self?.append(handle.availableData)
        }
        try process.run()
    }

    deinit {
        output.fileHandleForReading.readabilityHandler = nil
        if process.isRunning {
            process.terminate()
        }
        try? FileManager.default.removeItem(at: directory)
    }

    func send(_ commands: String...) {
        sendRaw(commands.map { $0 + "\n" }.joined())
    }

    func sendRaw(_ text: String) {
        input.fileHandleForWriting.write(Data(text.utf8))
    }

    /// Waits for the next output line matching `pattern` and returns it.
    @discardableResult
    func waitForLine(matching pattern: String, timeout: TimeInterval = 30) throws -> String {
        let regex = try NSRegularExpression(pattern: pattern)
        let deadline = Date().addingTimeInterval(timeout)
        condition.lock()
        defer { condition.unlock() }
        while true {
            while nextLine < lines.count {
                let line = lines[nextLine]
                nextLine += 1
                let range = NSRange(line.startIndex..., in: line)
                if regex.firstMatch(in: line, range: range) != nil {
                    return line
                }
            }
            guard condition.wait(until: deadline) else {
                throw EngineError.timedOut(pattern: pattern, output: lines.suffix(20).joined(separator: "\n"))
            }
        }
    }

    func quit(timeout: TimeInterval = 10) throws {
        send("quit")
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning {
            guard Date() < deadline else {
                throw EngineError.didNotExit
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
    }

    private func append(_ data: Data) {
        guard !data.isEmpty else { return }
        condition.lock()
        partial += String(decoding: data, as: UTF8.self)
        while let newline = partial.firstIndex(of: "\n") {
            lines.append(String(partial[..<newline]).trimmingCharacters(in: .whitespaces))
            partial = String(partial[partial.index(after: newline)...])
        }
        condition.broadcast()
        condition.unlock()
    }
}

private enum EngineError: Error, CustomStringConvertible {
    case timedOut(pattern: String, output: String)
    case didNotExit

    var description: String {
        switch self {
        case let .timedOut(pattern, output):
            return "No line matching \(pattern). Last output:\n\(output)"
        case .didNotExit:
            return "sjeng did not exit after quit"
        }
    }
}

/// The directory holding the built products, including the `sjeng` executable.
private var productsDirectory: URL {
    #if os(macOS)
    for bundle in Bundle.allBundles where bundle.bundlePath.hasSuffix(".xctest") {
        return bundle.bundleURL.deletingLastPathComponent()
    }
    fatalError("Couldn't find the products directory")
    #else
    return Bundle.main.bundleURL
    #endif
}
