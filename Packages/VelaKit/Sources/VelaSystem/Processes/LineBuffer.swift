import Foundation

/// Rebuilds whole lines from chunks that can split a line, or even a character, anywhere.
struct LineBuffer {
    private var pending = Data()

    mutating func lines(adding chunk: Data) -> [String] {
        pending.append(chunk)
        var pieces = pending.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
        pending = Data(pieces.popLast() ?? Data())
        return pieces.map { String(decoding: $0, as: UTF8.self) }
    }
}
