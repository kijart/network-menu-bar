import NetworkMenuBarKit
import SwiftUI

/// The extended view's table under a network row; every value copies on click.
struct InterfaceDetailsView: View {
    let details: InterfaceDetails
    let isActive: Bool
    @AppStorage(SettingsKey.showNetworkIcons) private var showNetworkIcons = true

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 4, verticalSpacing: 0) {
            ForEach(lines) { line in
                GridRow {
                    Text(verbatim: line.label)
                        .foregroundStyle(.secondary)
                    DetailValue(value: line.value, qualifier: line.qualifier)
                }
            }
        }
        .font(.system(size: 11.5))
        // Lines the labels up with the row title: row padding, dot and optional icon.
        .padding(.leading, showNetworkIcons ? 48 : 24)
        .padding(.bottom, 4)
    }

    private struct Line: Identifiable {
        let id: Int
        let label: String
        let value: String
        let qualifier: String?
    }

    private var lines: [Line] {
        var items: [(label: String, value: String, qualifier: String?)] = []
        func add(_ label: String, _ value: String, _ qualifier: String? = nil) {
            items.append((label, value, qualifier))
        }

        if let mac = details.mac {
            add("MAC", mac, DetailFormat.isPrivateMAC(mac) ? String(localized: "private") : nil)
        }
        guard isActive else { return numbered(items) }

        if let router = details.router { add("Router", router) }
        if let mask = details.subnetMask {
            add(String(localized: "Subnet"), mask, DetailFormat.prefixLength(mask: mask).map { "/\($0)" })
        }
        for (index, server) in details.dnsServers.enumerated() {
            add(index == 0 ? "DNS" : "", server)
        }
        if let link = details.link {
            add(String(localized: "Link"), link.speed, link.duplex.map(\.title))
        }
        if let wifi = details.wifi {
            if let channel = wifi.channel {
                let radio = [wifi.band.map(\.title), wifi.widthMHz.map { "\($0) MHz" }].compactMap { $0 }
                add(String(localized: "Channel"), "\(channel)", radio.isEmpty ? nil : radio.joined(separator: ", "))
            }
            if let rssi = wifi.rssi {
                add(String(localized: "Signal"), decibels(rssi), wifi.noise.map { String(localized: "noise \(decibels($0))") })
            }
            if let rate = wifi.transmitRate {
                add(String(localized: "Rate"), "\(Int(rate.rounded())) Mbit/s", wifi.generation.map { "Wi‑Fi \($0)" })
            }
        }
        if let server = details.server { add(String(localized: "Server"), server) }
        return numbered(items)
    }

    private func numbered(_ items: [(label: String, value: String, qualifier: String?)]) -> [Line] {
        items.enumerated().map { Line(id: $0.offset, label: $0.element.label, value: $0.element.value, qualifier: $0.element.qualifier) }
    }

    private func decibels(_ value: Int) -> String {
        "\(value) dBm".replacingOccurrences(of: "-", with: "−")
    }
}

private struct DetailValue: View {
    let value: String
    let qualifier: String?
    @State private var copied = false

    var body: some View {
        Button(action: copy) {
            HStack(spacing: 4) {
                if copied {
                    Label("Copied", systemImage: "checkmark")
                        .foregroundStyle(.secondary)
                } else {
                    Text(verbatim: value)
                        .font(.system(size: 11.5, design: .monospaced))
                    if let qualifier {
                        Text(verbatim: qualifier)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .buttonStyle(MenuItemButtonStyle(isCompact: true))
    }

    private func copy() {
        Clipboard.copy(value)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1))
            copied = false
        }
    }
}

private extension Duplex {
    var title: String {
        switch self {
        case .full: String(localized: "full duplex")
        case .half: String(localized: "half duplex")
        }
    }
}

private extension WiFiBand {
    var title: String {
        switch self {
        case .ghz2_4: "2.4 GHz"
        case .ghz5: "5 GHz"
        case .ghz6: "6 GHz"
        }
    }
}
