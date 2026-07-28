import XCTest
@testable import SomaCore

final class SSDPDiscoveryTests: XCTestCase {

    func testParsesLocationHeaderFromMSearchResponse() {
        let response = "HTTP/1.1 200 OK\r\n" +
            "CACHE-CONTROL: max-age=1800\r\n" +
            "LOCATION: http://10.0.0.5:1900/dd.xml\r\n" +
            "ST: urn:lge-com:service:webos-second-screen:1\r\n" +
            "\r\n"

        XCTAssertEqual(SSDPDiscovery.parseLocation(from: response), "http://10.0.0.5:1900/dd.xml")
    }

    func testParseLocationIsCaseInsensitiveAndTrimsWhitespace() {
        let response = "HTTP/1.1 200 OK\r\nlocation:   http://10.0.0.6:1900/dd.xml  \r\n\r\n"
        XCTAssertEqual(SSDPDiscovery.parseLocation(from: response), "http://10.0.0.6:1900/dd.xml")
    }

    func testParseLocationReturnsNilWhenHeaderMissing() {
        let response = "HTTP/1.1 200 OK\r\nST: upnp:rootdevice\r\n\r\n"
        XCTAssertNil(SSDPDiscovery.parseLocation(from: response))
    }

    func testExtractsFriendlyNameFromDeviceDescriptionXML() {
        let xml = """
        <?xml version="1.0"?>
        <root xmlns="urn:schemas-upnp-org:device-1-0">
          <device>
            <friendlyName>Living Room LG TV</friendlyName>
            <modelName>OLED55</modelName>
          </device>
        </root>
        """
        XCTAssertEqual(SSDPDiscovery.extract(tag: "friendlyName", from: xml), "Living Room LG TV")
    }

    func testExtractReturnsNilWhenTagMissing() {
        XCTAssertNil(SSDPDiscovery.extract(tag: "friendlyName", from: "<root></root>"))
    }
}
