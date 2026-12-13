import Foundation
import Darwin

final class NetworkStream: Sendable {
    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private let queue = DispatchQueue(label: "local.wanderingforest.samples", qos: .utility)

    init() throws {
        process.executableURL = URL(filePath: "/usr/bin/nettop")
        process.arguments = ["-n", "-x", "-L", "0", "-J", "interface,state,bytes_in,bytes_out"]
        process.environment = ["STDBUF1": "L", "LC_ALL": "C"]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    deinit {
        if process.isRunning { process.terminate() }
    }

    func next() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                continuation.resume(with: Result { try readSample() })
            }
        }
    }

    private func readSample() throws -> String {
        var descriptor = pollfd(fd: output.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16384)
        let deadline = ContinuousClock.now + .seconds(5)
        while ContinuousClock.now < deadline && data.count < 16 * 1024 * 1024 {
            let completeLine = data.last == UInt8(ascii: "\n")
            let status = poll(&descriptor, 1, completeLine ? 35 : 4000)
            if status < 0 && errno == EINTR { continue }
            if status == 0 && completeLine {
                let text = String(decoding: data, as: UTF8.self)
                if let header = text.range(of: "\n" + Snapshot.header, options: .backwards) {
                    return String(text[text.index(after: header.lowerBound)...])
                }
                return text
            }
            guard status > 0 else { break }
            let count = read(descriptor.fd, &buffer, buffer.count)
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { break }
            data.append(contentsOf: buffer.prefix(count))
        }
        throw MonitorError("The network sampler stopped responding. Reconnecting…")
    }
}
