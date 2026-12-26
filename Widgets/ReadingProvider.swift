import Foundation
import WidgetKit

/// A nil reading means that the value is unavailable on this Mac.
struct ReadingEntry<Reading: Sendable>: TimelineEntry {
    let date: Date
    let reading: Reading?
}

/// Takes one reading per timeline, because macOS limits how often a widget can refresh.
struct ReadingProvider<Reading: Sendable>: TimelineProvider {
    let sample: Reading
    let refreshInterval: TimeInterval
    let read: @Sendable () async -> Reading?

    func placeholder(in _: Context) -> ReadingEntry<Reading> {
        ReadingEntry(date: .now, reading: sample)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (ReadingEntry<Reading>) -> Void) {
        guard !context.isPreview else {
            completion(placeholder(in: context))
            return
        }
        Task { completion(await currentEntry()) }
    }

    func getTimeline(in _: Context, completion: @escaping @Sendable (Timeline<ReadingEntry<Reading>>) -> Void) {
        Task {
            let entry = await currentEntry()
            completion(Timeline(entries: [entry], policy: .after(entry.date + refreshInterval)))
        }
    }

    private func currentEntry() async -> ReadingEntry<Reading> {
        let reading = await read()
        return ReadingEntry(date: .now, reading: reading)
    }
}
