import Foundation

/// A program running in the background that reads and writes lines of text.
final class ChildProcess: Sendable {
    /// Each line of output. Ends when the program does.
    let lines: AsyncStream<Data>
    private let input: FileHandle
    private let process: Process

    init(
        executable: URL, arguments: [String], environment: [String: String], folder: URL
    ) throws {
        let process = Process()
        // Arguments go straight to the program. No shell reads them.
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = folder
        let input = Pipe()
        let output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        // Discarded: every problem Gilbert handles is reported in the output.
        process.standardError = FileHandle.nullDevice

        self.process = process
        self.input = input.fileHandleForWriting
        // Writing after the program has ended should throw an error, not end Gilbert.
        _ = fcntl(self.input.fileDescriptor, F_SETNOSIGPIPE, 1)
        let (lines, continuation) = AsyncStream<Data>.makeStream()
        self.lines = lines
        try process.run()

        let reader = output.fileHandleForReading
        Thread.detachNewThread {
            // Output arrives in chunks that can end partway through a line.
            var buffer = Data()
            while case let chunk = reader.availableData, !chunk.isEmpty {
                buffer.append(chunk)
                while let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                    continuation.yield(Data(buffer[buffer.startIndex..<end]))
                    buffer = Data(buffer[buffer.index(after: end)...])
                }
            }
            if !buffer.isEmpty { continuation.yield(buffer) }
            continuation.finish()
        }
    }

    var isRunning: Bool { process.isRunning }

    func send(_ line: Data) throws {
        try input.write(contentsOf: line + Data("\n".utf8))
    }

    /// Asks the program to exit by closing its input, then ends it if it takes too long.
    func close(within limit: Duration = .seconds(1)) async {
        try? input.close()
        let deadline = ContinuousClock.now + limit
        while isRunning, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        await kill()
    }

    func kill() async {
        if isRunning { Darwin.kill(process.processIdentifier, SIGKILL) }
        while isRunning { try? await Task.sleep(for: .milliseconds(5)) }
    }
}
