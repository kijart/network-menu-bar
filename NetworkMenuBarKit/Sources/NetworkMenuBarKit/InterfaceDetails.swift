import CoreWLAN
import Foundation

public enum Duplex: Sendable, Equatable {
    case full
    case half
}

public struct LinkInfo: Sendable, Equatable {
    /// e.g. "2.5 Gbit/s", or the raw media subtype when it has no speed.
    public let speed: String
    public let duplex: Duplex?

    public init(speed: String, duplex: Duplex?) {
        self.speed = speed
        self.duplex = duplex
    }
}

public enum WiFiBand: Sendable, Equatable {
    case ghz2_4
    case ghz5
    case ghz6
}

public struct WiFiDetails: Sendable, Equatable {
    public let channel: Int?
    public let band: WiFiBand?
    public let widthMHz: Int?
    public let rssi: Int?
    public let noise: Int?
    /// Mbit/s.
    public let transmitRate: Double?
    /// 4…7 (Wi‑Fi 4 to 7); `nil` for older PHY modes.
    public let generation: Int?

    public init(channel: Int?, band: WiFiBand?, widthMHz: Int?, rssi: Int?, noise: Int?, transmitRate: Double?, generation: Int?) {
        self.channel = channel
        self.band = band
        self.widthMHz = widthMHz
        self.rssi = rssi
        self.noise = noise
        self.transmitRate = transmitRate
        self.generation = generation
    }
}

/// Details shown in the extended view, read on demand.
public struct InterfaceDetails: Sendable, Equatable {
    public var mac: String?
    public var router: String?
    public var subnetMask: String?
    public var dnsServers: [String]
    public var link: LinkInfo?
    public var wifi: WiFiDetails?
    /// The VPN server as stored in its configuration, e.g. "vpn.example.com:51820".
    public var server: String?

    public init(
        mac: String? = nil,
        router: String? = nil,
        subnetMask: String? = nil,
        dnsServers: [String] = [],
        link: LinkInfo? = nil,
        wifi: WiFiDetails? = nil,
        server: String? = nil
    ) {
        self.mac = mac
        self.router = router
        self.subnetMask = subnetMask
        self.dnsServers = dnsServers
        self.link = link
        self.wifi = wifi
        self.server = server
    }
}

public enum DetailFormat {
    /// "255.255.255.0" → 24; `nil` for invalid or non-contiguous masks.
    public static func prefixLength(mask: String) -> Int? {
        let octets = mask.split(separator: ".").compactMap { UInt8($0) }
        guard octets.count == 4 else { return nil }
        let bits = octets.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        let length = bits.leadingZeroBitCount == 0 ? (~bits).leadingZeroBitCount : 0
        guard bits == (length == 0 ? 0 : UInt32.max << (32 - length)) else { return nil }
        return length
    }

    /// The locally administered bit, set on the per-network addresses macOS uses for Wi‑Fi.
    public static func isPrivateMAC(_ mac: String) -> Bool {
        guard let first = mac.split(separator: ":").first, let octet = UInt8(first, radix: 16) else { return false }
        return octet & 0x02 != 0
    }

    public static func macString(bytes: [UInt8]) -> String? {
        guard bytes.count == 6 else { return nil }
        return bytes.map { String(format: "%02x", $0) }.joined(separator: ":")
    }

    /// Reads the current media of `SCNetworkInterfaceCopyMediaOptions`, e.g. "2500Base-T" + "full-duplex".
    public static func link(media: [String: Any]) -> LinkInfo? {
        guard let subtype = media["MediaSubType"] as? String, subtype != "none" else { return nil }
        let options = media["MediaOptions"] as? [String] ?? []
        let duplex: Duplex? = options.contains("full-duplex") ? .full : options.contains("half-duplex") ? .half : nil
        return LinkInfo(speed: speed(subtype: subtype) ?? subtype, duplex: duplex)
    }

    private static func speed(subtype: String) -> String? {
        let digits = subtype.prefix { $0.isNumber }
        guard let value = Int(digits) else { return nil }
        let megabits = subtype.dropFirst(digits.count).first == "G" ? value * 1000 : value
        guard megabits >= 1000 else { return "\(megabits) Mbit/s" }
        let gigabits = Double(megabits) / 1000
        let text = gigabits == gigabits.rounded() ? String(Int(gigabits)) : String(gigabits)
        return "\(text) Gbit/s"
    }

    public static func generation(phyMode: Int) -> Int? {
        switch CWPHYMode(rawValue: phyMode) {
        case .mode11n: 4
        case .mode11ac: 5
        case .mode11ax: 6
        default: nil
        }
    }
}
