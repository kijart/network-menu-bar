import CoreWLAN
import Darwin
import Foundation
import SystemConfiguration

public protocol InterfaceDetailsReading: Sendable {
    /// Details keyed by BSD name; names with nothing to show are left out.
    func read(bsdNames: [String]) -> [String: InterfaceDetails]
}

/// Reads the extended view's details only when asked, so the normal menu and idle cost stay unchanged.
public struct InterfaceDetailsReader: InterfaceDetailsReading {
    public init() {}

    public func read(bsdNames: [String]) -> [String: InterfaceDetails] {
        let names = Set(bsdNames)
        let store = SCDynamicStoreCreate(nil, "NetworkMenuBar" as CFString, nil, nil)
        var details = (store.map(Self.stateValues).map(Self.stateDetails) ?? [:]).filter { names.contains($0.key) }

        for (name, mac) in Self.macAddresses() where names.contains(name) {
            details[name, default: InterfaceDetails()].mac = mac
        }
        for (name, link) in Self.ethernetLinks() where names.contains(name) {
            details[name, default: InterfaceDetails()].link = link
        }
        for (name, wifi) in Self.wifiDetails() where names.contains(name) {
            details[name, default: InterfaceDetails()].wifi = wifi
        }
        if let store {
            for (name, server) in Self.vpnServers(store: store) where names.contains(name) {
                details[name, default: InterfaceDetails()].server = server
            }
        }
        return details
    }

    static func stateValues(store: SCDynamicStore) -> [String: Any] {
        let patterns = ["State:/Network/Service/[^/]+/(IPv4|DNS)"] as CFArray
        return SCDynamicStoreCopyMultiple(store, nil, patterns) as? [String: Any] ?? [:]
    }

    /// Router, subnet mask and DNS servers per interface. The service is matched through its IPv4
    /// `InterfaceName`, which also covers Network Extension VPNs and their session service IDs.
    static func stateDetails(values: [String: Any]) -> [String: InterfaceDetails] {
        var result: [String: InterfaceDetails] = [:]
        for (key, value) in values where key.hasSuffix("/IPv4") {
            guard let ipv4 = value as? [String: Any], let name = ipv4["InterfaceName"] as? String else { continue }
            let serviceKey = key.dropLast("IPv4".count)
            let dns = values[serviceKey + "DNS"] as? [String: Any]
            result[name] = InterfaceDetails(
                router: ipv4["Router"] as? String,
                subnetMask: (ipv4["SubnetMasks"] as? [String])?.first,
                dnsServers: dns?["ServerAddresses"] as? [String] ?? []
            )
        }
        return result
    }

    /// CoreWLAN reports 0 for readings it doesn't have.
    static func wifiDetails(
        channel: Int?, band: WiFiBand?, widthMHz: Int?, rssi: Int, noise: Int, transmitRate: Double, phyMode: Int
    ) -> WiFiDetails? {
        let details = WiFiDetails(
            channel: channel,
            band: band,
            widthMHz: widthMHz,
            rssi: rssi == 0 ? nil : rssi,
            noise: noise == 0 ? nil : noise,
            transmitRate: transmitRate == 0 ? nil : transmitRate,
            generation: DetailFormat.generation(phyMode: phyMode)
        )
        let empty = WiFiDetails(channel: nil, band: nil, widthMHz: nil, rssi: nil, noise: nil, transmitRate: nil, generation: nil)
        return details == empty ? nil : details
    }

    static func macAddresses() -> [String: String] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [:] }
        defer { freeifaddrs(head) }

        var result: [String: String] = [:]
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            guard let address = pointer.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK) else { continue }
            let bytes = address.withMemoryRebound(to: sockaddr_dl.self, capacity: 1) { link -> [UInt8] in
                let offset = MemoryLayout<sockaddr_dl>.offset(of: \.sdl_data)! + Int(link.pointee.sdl_nlen)
                let start = UnsafeRawPointer(link).advanced(by: offset).assumingMemoryBound(to: UInt8.self)
                return Array(UnsafeBufferPointer(start: start, count: Int(link.pointee.sdl_alen)))
            }
            if let mac = DetailFormat.macString(bytes: bytes) {
                result[String(cString: pointer.pointee.ifa_name)] = mac
            }
        }
        return result
    }

    static func ethernetLinks() -> [String: LinkInfo] {
        guard let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] else { return [:] }
        var result: [String: LinkInfo] = [:]
        for interface in interfaces where SCNetworkInterfaceGetInterfaceType(interface) == kSCNetworkInterfaceTypeEthernet {
            // The active media is the negotiated link; the current one is the configured mode ("autoselect").
            var current: Unmanaged<CFDictionary>?
            var active: Unmanaged<CFDictionary>?
            guard let name = SCNetworkInterfaceGetBSDName(interface) as String?,
                  SCNetworkInterfaceCopyMediaOptions(interface, &current, &active, nil, false) else { continue }
            current?.release()
            guard let media = active?.takeRetainedValue() as? [String: Any],
                  let link = DetailFormat.link(media: media) else { continue }
            result[name] = link
        }
        return result
    }

    static func wifiDetails() -> [String: WiFiDetails] {
        var result: [String: WiFiDetails] = [:]
        for interface in CWWiFiClient.shared().interfaces() ?? [] where interface.powerOn() {
            guard let name = interface.interfaceName else { continue }
            let channel = interface.wlanChannel()
            let details = wifiDetails(
                channel: channel?.channelNumber,
                band: channel.flatMap { band($0.channelBand) },
                widthMHz: channel.flatMap { widthMHz($0.channelWidth) },
                rssi: interface.rssiValue(),
                noise: interface.noiseMeasurement(),
                transmitRate: interface.transmitRate(),
                phyMode: interface.activePHYMode().rawValue
            )
            result[name] = details
        }
        return result
    }

    private static func band(_ band: CWChannelBand) -> WiFiBand? {
        switch band {
        case .band2GHz: .ghz2_4
        case .band5GHz: .ghz5
        case .band6GHz: .ghz6
        default: nil
        }
    }

    private static func widthMHz(_ width: CWChannelWidth) -> Int? {
        switch width {
        case .width20MHz: 20
        case .width40MHz: 40
        case .width80MHz: 80
        case .width160MHz: 160
        default: nil
        }
    }

    /// The server comes from the VPN's `Setup:` service, found through the ID `vpnServices` matched.
    static func vpnServers(store: SCDynamicStore) -> [String: String] {
        var result: [String: String] = [:]
        for service in SystemStateReader.vpnServices(store: store) {
            guard let name = service.bsdName, let serviceID = service.serviceID,
                  let vpn = SCDynamicStoreCopyValue(store, "Setup:/Network/Service/\(serviceID)/VPN" as CFString) as? [String: Any],
                  let server = vpn["RemoteAddress"] as? String else { continue }
            result[name] = server
        }
        return result
    }
}
