import CoreWLAN
import Testing
@testable import NetworkMenuBarKit

private let ipv4Key = "State:/Network/Service/AAA/IPv4"
private let dnsKey = "State:/Network/Service/AAA/DNS"

@Test func stateDetailsMatchByInterfaceName() {
    let details = InterfaceDetailsReader.stateDetails(values: [
        ipv4Key: ["InterfaceName": "en9", "Router": "10.10.10.1", "SubnetMasks": ["255.255.255.0"]],
        dnsKey: ["ServerAddresses": ["10.10.10.1", "1.1.1.1"]],
    ])
    #expect(details["en9"] == InterfaceDetails(router: "10.10.10.1", subnetMask: "255.255.255.0", dnsServers: ["10.10.10.1", "1.1.1.1"]))
}

@Test func vpnSessionServiceIsFoundByInterfaceName() {
    // Network Extension VPNs publish State: keys under a session ID unrelated to their Setup: ID.
    let details = InterfaceDetailsReader.stateDetails(values: [
        "State:/Network/Service/SESSION-1/IPv4": ["InterfaceName": "utun4"],
        "State:/Network/Service/SESSION-1/DNS": ["ServerAddresses": ["10.8.0.1"]],
    ])
    #expect(details["utun4"]?.dnsServers == ["10.8.0.1"])
    #expect(details["utun4"]?.router == nil)
}

@Test func dnsWithoutAnIPv4EntryIsIgnored() {
    #expect(InterfaceDetailsReader.stateDetails(values: [dnsKey: ["ServerAddresses": ["1.1.1.1"]]]).isEmpty)
}

@Test func wifiZeroReadingsAreDropped() {
    #expect(InterfaceDetailsReader.wifiDetails(channel: nil, band: nil, widthMHz: nil, rssi: 0, noise: 0, transmitRate: 0, phyMode: 0) == nil)
    let partial = InterfaceDetailsReader.wifiDetails(
        channel: 36, band: .ghz5, widthMHz: 80, rssi: -58, noise: 0, transmitRate: 866, phyMode: CWPHYMode.mode11ax.rawValue
    )
    #expect(partial == WiFiDetails(channel: 36, band: .ghz5, widthMHz: 80, rssi: -58, noise: nil, transmitRate: 866, generation: 6))
}
