import AppKit
import Foundation
import SwiftUI
import Testing

@testable import Tinycast

/// The unlock page is plain values and closures, so it can be drawn off-screen and looked at — which is
/// how the dots and the Touch ID button's corner are checked without a screen to look at.
@MainActor
@Suite struct FolderUnlockPageTests {
    @Test func theDigitsAreWhateverWasTypedThatAreDigits() {
        #expect(PINDigits.sanitize("12") == "12")
        #expect(PINDigits.sanitize("1a2b") == "12")
        #expect(PINDigits.sanitize("123456") == "1234", "four dots, four digits")
        #expect(PINDigits.sanitize("abc") == "")
        #expect(PINDigits.sanitize("") == "")
    }

    /// Draws the page at a known size and keeps the picture, so where the button lands can be seen
    /// rather than assumed.
    @Test func thePageDrawsItsDotsAndItsButton() throws {
        let page = FolderUnlockPage(
            name: "Dev tools", displayed: "12", typed: nil, showsPIN: true, failure: nil,
            isAuthenticating: false, onTouchID: {})
        .frame(width: 700, height: 420)
        .background(Color(white: 0.12))

        let renderer = ImageRenderer(content: page)
        renderer.scale = 2
        let image = try #require(renderer.nsImage)
        let data = try #require(image.tiffRepresentation)
        let rep = try #require(NSBitmapImageRep(data: data))
        let png = try #require(rep.representation(using: .png, properties: [:]))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("valecast-unlock-page.png")
        try png.write(to: url)
        print("snapshot: \(url.path)")
        #expect(image.size.width == 700)
    }
}
