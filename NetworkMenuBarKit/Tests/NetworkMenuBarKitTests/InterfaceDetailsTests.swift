import CoreWLAN
import Testing
@testable import NetworkMenuBarKit

@Test func prefixLengthOfCommonMasks() {
    #expect(DetailFormat.prefixLength(mask: "255.255.255.0") == 24)
    #expect(DetailFormat.prefixLength(mask: "255.255.0.0") == 16)
    #expect(DetailFormat.prefixLength(mask: "255.255.255.255") == 32)
    #expect(DetailFormat.prefixLength(mask: "255.255.252.0") == 22)
}

@Test func prefixLengthRejectsInvalidMasks() {
    #expect(DetailFormat.prefixLength(mask: "255.0.255.0") == nil)
    #expect(DetailFormat.prefixLength(mask: "nonsense") == nil)
}

@Test func privateMACHasTheLocallyAdministeredBit() {
    #expect(DetailFormat.isPrivateMAC("4a:7f:ec:7a:c0:4e"))
    #expect(!DetailFormat.isPrivateMAC("00:e0:4c:68:00:16"))
}

@Test func macStringFormatsSixBytes() {
    #expect(DetailFormat.macString(bytes: [0x00, 0xE0, 0x4C, 0x68, 0x00, 0x16]) == "00:e0:4c:68:00:16")
    #expect(DetailFormat.macString(bytes: [0, 0, 0]) == nil)
}

@Test func linkFromMediaOptions() {
    #expect(DetailFormat.link(media: ["MediaSubType": "2500Base-T", "MediaOptions": ["full-duplex"]])
        == LinkInfo(speed: "2.5 Gbit/s", duplex: .full))
    #expect(DetailFormat.link(media: ["MediaSubType": "100baseTX", "MediaOptions": ["half-duplex"]])
        == LinkInfo(speed: "100 Mbit/s", duplex: .half))
    #expect(DetailFormat.link(media: ["MediaSubType": "1000baseT", "MediaOptions": [String]()])
        == LinkInfo(speed: "1 Gbit/s", duplex: nil))
    #expect(DetailFormat.link(media: ["MediaSubType": "10GbaseT"]) == LinkInfo(speed: "10 Gbit/s", duplex: nil))
}

@Test func linkFallsBackToTheRawSubtype() {
    #expect(DetailFormat.link(media: ["MediaSubType": "autoselect"]) == LinkInfo(speed: "autoselect", duplex: nil))
    #expect(DetailFormat.link(media: ["MediaSubType": "none"]) == nil)
    #expect(DetailFormat.link(media: [:]) == nil)
}

@Test func generationFromPHYMode() {
    #expect(DetailFormat.generation(phyMode: CWPHYMode.mode11n.rawValue) == 4)
    #expect(DetailFormat.generation(phyMode: CWPHYMode.mode11ac.rawValue) == 5)
    #expect(DetailFormat.generation(phyMode: CWPHYMode.mode11ax.rawValue) == 6)
    #expect(DetailFormat.generation(phyMode: CWPHYMode.mode11g.rawValue) == nil)
}
