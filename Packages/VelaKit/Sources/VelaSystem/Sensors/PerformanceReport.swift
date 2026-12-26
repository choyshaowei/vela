import CoreFoundation
import Darwin
import Foundation

/// Counters that macOS keeps about its own hardware, read without administrator rights.
/// The functions are private, so they are looked up at runtime and a missing one only disables this reader.
final class PerformanceReport {
    struct Channel: Equatable {
        enum Value: Equatable {
            case count(Int64, unit: String)
            /// Time spent in each state, in the order the hardware lists them.
            case states([State])
        }

        struct State: Equatable {
            var name: String
            var time: Int64
        }

        var group: String
        var subgroup: String
        var name: String
        var value: Value
    }

    private typealias CopyChannels = @convention(c) (CFString?, CFString?, UInt64, UInt64, UInt64) -> Unmanaged<CFMutableDictionary>?
    private typealias Subscribe = @convention(c) (
        UnsafeRawPointer?, CFMutableDictionary, UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>, UInt64, CFTypeRef?
    ) -> Unmanaged<CFTypeRef>?
    private typealias CreateSamples = @convention(c) (CFTypeRef, CFMutableDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
    private typealias CreateDelta = @convention(c) (CFDictionary, CFDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
    private typealias GetText = @convention(c) (CFDictionary) -> Unmanaged<CFString>?
    private typealias GetNumber = @convention(c) (CFDictionary) -> Int32
    private typealias GetStateName = @convention(c) (CFDictionary, Int32) -> Unmanaged<CFString>?
    private typealias GetValue = @convention(c) (CFDictionary, Int32) -> Int64

    private struct Library {
        let copyChannels: CopyChannels
        let subscribe: Subscribe
        let createSamples: CreateSamples
        let createDelta: CreateDelta
        let group, subgroup, name, unit: GetText
        let format, stateCount: GetNumber
        let stateName: GetStateName
        let count, stateTime: GetValue

        init?() {
            guard let library = dlopen("/usr/lib/libIOReport.dylib", RTLD_LAZY) else { return nil }

            func function<Function>(_ name: String, as type: Function.Type) -> Function? {
                dlsym(library, name).map { unsafeBitCast($0, to: type) }
            }

            guard let copyChannels = function("IOReportCopyChannelsInGroup", as: CopyChannels.self),
                  let subscribe = function("IOReportCreateSubscription", as: Subscribe.self),
                  let createSamples = function("IOReportCreateSamples", as: CreateSamples.self),
                  let createDelta = function("IOReportCreateSamplesDelta", as: CreateDelta.self),
                  let group = function("IOReportChannelGetGroup", as: GetText.self),
                  let subgroup = function("IOReportChannelGetSubGroup", as: GetText.self),
                  let name = function("IOReportChannelGetChannelName", as: GetText.self),
                  let unit = function("IOReportChannelGetUnitLabel", as: GetText.self),
                  let format = function("IOReportChannelGetFormat", as: GetNumber.self),
                  let stateCount = function("IOReportStateGetCount", as: GetNumber.self),
                  let stateName = function("IOReportStateGetNameForIndex", as: GetStateName.self),
                  let count = function("IOReportSimpleGetIntegerValue", as: GetValue.self),
                  let stateTime = function("IOReportStateGetResidency", as: GetValue.self)
            else { return nil }
            self.copyChannels = copyChannels
            self.subscribe = subscribe
            self.createSamples = createSamples
            self.createDelta = createDelta
            (self.group, self.subgroup, self.name, self.unit) = (group, subgroup, name, unit)
            (self.format, self.stateCount, self.stateName) = (format, stateCount, stateName)
            (self.count, self.stateTime) = (count, stateTime)
        }
    }

    private static let listKey = "IOReportChannels"
    /// Longer gaps, such as sleep, would hide what is happening now behind an average.
    private static let longestGap = Duration.seconds(30)
    private static let countFormat: Int32 = 1
    private static let stateFormat: Int32 = 2

    private let library: Library
    private let subscription: CFTypeRef
    private let channels: CFMutableDictionary
    private var last: (samples: CFDictionary, time: ContinuousClock.Instant)?

    /// Subscribes only to the channels that `isIncluded` accepts, because sampling all of them is slow.
    /// Returns nil when this Mac has none of them.
    init?(groups: [String], isIncluded: (_ group: String, _ subgroup: String, _ name: String) -> Bool) {
        guard let library = Library() else { return nil }
        var found: [NSDictionary] = []
        var wanted: NSMutableDictionary?
        for group in groups {
            guard let all = library.copyChannels(group as CFString, nil, 0, 0, 0)?.takeRetainedValue() else { continue }
            let dictionary = all as NSMutableDictionary
            wanted = wanted ?? dictionary
            found += (dictionary[Self.listKey] as? [NSDictionary] ?? []).filter { channel in
                isIncluded(group, Self.text(library.subgroup, channel), Self.text(library.name, channel))
            }
        }
        guard let wanted, !found.isEmpty else { return nil }
        wanted[Self.listKey] = NSMutableArray(array: found)

        var subscribed: Unmanaged<CFMutableDictionary>?
        guard let subscription = library.subscribe(nil, wanted as CFMutableDictionary, &subscribed, 0, nil)?.takeRetainedValue(),
              let channels = subscribed?.takeRetainedValue()
        else { return nil }
        self.library = library
        self.subscription = subscription
        self.channels = channels
    }

    /// Returns what changed since the last call and how long that was, or nil on the first call and after a long gap.
    func changes() -> (channels: [Channel], seconds: Double)? {
        guard let samples = library.createSamples(subscription, channels, nil)?.takeRetainedValue() else { return nil }
        let now = ContinuousClock.now
        defer { last = (samples, now) }
        guard let last, now - last.time <= Self.longestGap, let delta = library.createDelta(last.samples, samples, nil)?.takeRetainedValue() else { return nil }
        let list = (delta as NSDictionary)[Self.listKey] as? [NSDictionary] ?? []
        let elapsed = (now - last.time) / .seconds(1)
        return elapsed > 0 ? (list.compactMap(channel), elapsed) : nil
    }

    private func channel(_ item: NSDictionary) -> Channel? {
        let raw = item as CFDictionary
        let value: Channel.Value
        switch library.format(raw) {
        case Self.countFormat:
            value = .count(library.count(raw, 0), unit: Self.text(library.unit, item))
        case Self.stateFormat:
            value = .states((0..<max(library.stateCount(raw), 0)).map { index in
                Channel.State(
                    name: library.stateName(raw, index)?.takeUnretainedValue() as String? ?? "",
                    time: library.stateTime(raw, index)
                )
            })
        default:
            return nil
        }
        return Channel(
            group: Self.text(library.group, item), subgroup: Self.text(library.subgroup, item),
            name: Self.text(library.name, item), value: value
        )
    }

    private static func text(_ get: GetText, _ item: NSDictionary) -> String {
        let text = get(item as CFDictionary)?.takeUnretainedValue() as String?
        return text?.trimmingCharacters(in: .whitespaces) ?? ""
    }
}

extension PerformanceReport.Channel {
    /// Average power over `seconds`, for channels that count energy.
    func watts(over seconds: Double) -> Double? {
        guard case .count(let amount, let unit) = value, amount >= 0, seconds > 0 else { return nil }
        let scales = ["mJ": 1e-3, "uJ": 1e-6, "µJ": 1e-6, "nJ": 1e-9]
        return scales[unit].map { Double(amount) * $0 / seconds }
    }

    /// Share of the time spent in any state except the first, which is the lowest. Nil when nothing was counted.
    var shareAboveLowest: Double? {
        guard case .states(let states) = value, let lowest = states.first else { return nil }
        return share(of: lowest.name).map { 1 - $0 }
    }

    /// Share of the time spent in the named state. Nil when nothing was counted.
    func share(of name: String) -> Double? {
        guard case .states(let states) = value else { return nil }
        let total = states.reduce(0) { $0 + max($1.time, 0) }
        let time = states.first { $0.name == name }?.time ?? 0
        return total > 0 ? Double(max(time, 0)) / Double(total) : nil
    }
}
