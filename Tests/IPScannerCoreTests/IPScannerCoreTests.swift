import Foundation
import Testing
@testable import IPScannerCore

@Test func ipv4ParsesValidAddresses() {
    #expect(IPv4Address(string: "192.168.1.1")?.dottedDecimal == "192.168.1.1")
    #expect(IPv4Address(string: "0.0.0.0")?.rawValue == 0)
    #expect(IPv4Address(string: "255.255.255.255")?.rawValue == UInt32.max)
}

@Test func ipv4RejectsInvalidAddresses() {
    #expect(IPv4Address(string: "") == nil)
    #expect(IPv4Address(string: "1.2.3") == nil)
    #expect(IPv4Address(string: "1.2.3.256") == nil)
    #expect(IPv4Address(string: "1.2.3.4.5") == nil)
    #expect(IPv4Address(string: " 1.2.3.4") == nil)
    #expect(IPv4Address(string: "1.2.3.4 ") == nil)
    #expect(IPv4Address(string: "+1.2.3.4") == nil)
    #expect(IPv4Address(string: "-1.2.3.4") == nil)
    #expect(IPv4Address(string: "01.2.3.4") == nil)
    #expect(IPv4Address(string: "1..3.4") == nil)
}

@Test func cidrSubnetParsesAndComputesBounds() throws {
    let subnet = try #require(IPv4Subnet(cidr: "192.168.1.0/24"))
    #expect(subnet.network.dottedDecimal == "192.168.1.0")
    #expect(subnet.broadcast.dottedDecimal == "192.168.1.255")
    #expect(subnet.netmask.prefixLength == 24)
    let hosts = subnet.scanAddresses()
    #expect(hosts.first?.dottedDecimal == "192.168.1.1")
    #expect(hosts.last?.dottedDecimal == "192.168.1.254")
    #expect(hosts.count == 254)
}

@Test func cidrSlash31And32IncludeEdgeAddresses() throws {
    let slash31 = try #require(IPv4Subnet(cidr: "192.168.1.0/31"))
    let hosts31 = slash31.scanAddresses()
    #expect(hosts31.map(\.dottedDecimal) == ["192.168.1.0", "192.168.1.1"])

    let slash32 = try #require(IPv4Subnet(cidr: "192.168.1.10/32"))
    #expect(slash32.scanAddresses().map(\.dottedDecimal) == ["192.168.1.10"])
}

@Test func netmaskRejectsNonContiguous() {
    #expect(IPv4Netmask(dottedDecimal: "255.255.255.0") != nil)
    #expect(IPv4Netmask(dottedDecimal: "255.0.255.0") == nil)
}

@Test func subnetValidationEnforcesCapAndPrivateRanges() throws {
    let allowed = try #require(IPv4Subnet(cidr: "192.168.0.0/22"))
    try allowed.validateForScanning()

    let tooLarge = try #require(IPv4Subnet(cidr: "192.168.0.0/21"))
    #expect(throws: IPv4SubnetError.hostCountExceedsLimit(tooLarge.hostCount)) {
        try tooLarge.validateForScanning()
    }

    let publicRange = try #require(IPv4Subnet(cidr: "8.8.8.0/24"))
    #expect(throws: IPv4SubnetError.notPrivateOrLinkLocal) {
        try publicRange.validateForScanning()
    }

    let documentation = try #require(IPv4Subnet(cidr: "192.0.2.0/24"))
    try documentation.validateForScanning(allowDocumentationRanges: true)
}

@Test func hostSortingAndFormatting() {
    let hosts = [
        HostRecord(ip: "10.0.0.2", hostname: "beta", latencyMilliseconds: 20),
        HostRecord(ip: "10.0.0.1", hostname: "alpha", latencyMilliseconds: 5),
        HostRecord(ip: "10.0.0.3", latencyMilliseconds: nil),
    ]
    let byIP = HostFormatting.sortHosts(hosts, mode: .ip)
    #expect(byIP.map(\.ip) == ["10.0.0.1", "10.0.0.2", "10.0.0.3"])

    let byLatency = HostFormatting.sortHosts(hosts, mode: .latency)
    #expect(byLatency.first?.ip == "10.0.0.1")

    #expect(HostFormatting.latencyBadge(milliseconds: nil) == "-")
    #expect(HostFormatting.latencyBadge(milliseconds: 0.5) == "<1 ms")
    #expect(HostFormatting.latencyBadge(milliseconds: 12.4) == "12 ms")
    #expect(HostFormatting.openPortsSummary(ports: [443, 80]) == "80, 443")
    #expect(HostFormatting.openPortsSummary(ports: []) == "No open ports")
}

@Test func searchAndFilter() {
    let host = HostRecord(
        ip: "192.168.1.20",
        hostname: "Living-Room",
        openPorts: [80],
        bonjourServices: [BonjourServiceRecord(name: "My Printer", type: "_ipp._tcp")]
    )
  #expect(HostSearch.matches(host: host, query: "192"))
    #expect(HostSearch.matches(host: host, query: "living"))
    #expect(HostSearch.matches(host: host, query: "80"))
    #expect(HostSearch.matches(host: host, query: "printer"))
    #expect(!HostSearch.matches(host: host, query: "nope"))

    let namedOnly = HostSearch.filter(hosts: [host], mode: .named)
    #expect(namedOnly.count == 1)
    let openOnly = HostSearch.filter(
        hosts: [host, HostRecord(ip: "192.168.1.2")],
        mode: .openPorts
    )
    #expect(openOnly.count == 1)
}

@Test func shareAndScanSummaryText() {
    let host = HostRecord(ip: "192.0.2.10", hostname: "Example", latencyMilliseconds: 3.2, openPorts: [80])
    let share = HostFormatting.hostShareSummary(host: host)
    #expect(share.contains("192.0.2.10"))
    #expect(share.contains("80"))
    #expect(HostFormatting.scanSummaryLine(hostCount: 2, durationSeconds: 4.2, subnet: "192.0.2.0/24").contains("192.0.2.0/24"))
}

@Test func scanHistoryRoundTripAndBound() throws {
    let scan = ScanRecord(
        durationSeconds: 3.5,
        subnetCIDR: "192.0.2.0/24",
        hosts: [HostRecord(ip: "192.0.2.1")]
    )
    let data = try ScanHistoryStore.encode([scan])
    let decoded = try ScanHistoryStore.decode(from: data)
    #expect(decoded.count == 1)
    #expect(decoded[0].subnetCIDR == scan.subnetCIDR)

    var items: [ScanRecord] = []
    for index in 0 ..< 25 {
        items = ScanHistoryStore.append(
            ScanRecord(durationSeconds: 1, subnetCIDR: "192.0.2.0/24", hosts: []),
            to: items
        )
        if index >= 19 {
            #expect(items.count == 20)
        }
    }
}