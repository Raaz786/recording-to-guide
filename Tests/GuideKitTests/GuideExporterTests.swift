import CoreGraphics
import Foundation
import Testing
@testable import GuideKit

@Suite struct GuideExporterTests {
    private let guide = Guide(title: "Export a <report>", steps: [
        GuideStep(number: 1, time: 1.5, text: "Open Settings & pick Export.", source: .spoken),
        GuideStep(number: 2, time: 3.5, text: "", source: .none),
    ])

    private let images = ["step-01.png": Data([1, 2, 3]), "step-02.png": Data([4, 5, 6])]

    private func temporaryFolder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("rtg-export-\(UUID().uuidString)")
    }

    @Test func markdownListsEachStepWithItsImage() {
        let expected = """
        # Export a <report>

        ## Step 1

        Open Settings & pick Export.

        ![Step 1](images/step-01.png)

        ## Step 2

        _Describe this step._

        ![Step 2](images/step-02.png)

        """
        #expect(GuideExporter.markdown(for: guide) == expected)
    }

    @Test func htmlEscapesTextAndEmbedsImages() {
        let html = GuideExporter.html(for: guide, images: images)
        #expect(html.contains("<h1>Export a &lt;report&gt;</h1>"))
        #expect(html.contains("<p>Open Settings &amp; pick Export.</p>"))
        #expect(html.contains("<p><em>Describe this step.</em></p>"))
        #expect(html.contains("src=\"data:image/png;base64,AQID\""))
    }

    @Test func writingMarkdownCreatesTheGuideAndAnImagesFolder() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try GuideExporter.write(guide: guide, images: images, to: folder, format: .markdown)
        #expect(file.lastPathComponent == "guide.md")
        #expect(try String(contentsOf: file, encoding: .utf8).hasPrefix("# Export a <report>"))
        #expect(try Data(contentsOf: folder.appendingPathComponent("images/step-01.png")) == Data([1, 2, 3]))
        #expect(try Data(contentsOf: folder.appendingPathComponent("images/step-02.png")) == Data([4, 5, 6]))
    }

    @Test func writingHTMLCreatesOneFile() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try GuideExporter.write(guide: guide, images: images, to: folder, format: .html)
        #expect(file.lastPathComponent == "guide.html")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["guide.html"])
    }

    @Test func imagesWiderThanTheLimitAreScaledDownAndEncodedAsPNG() throws {
        let context = CGContext(
            data: nil, width: 400, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        let image = context.makeImage()!
        let scaled = ImageCoding.scaled(image, maxWidth: 100)
        #expect(scaled.width == 100)
        #expect(scaled.height == 50)
        #expect(ImageCoding.scaled(image, maxWidth: 800).width == 400)
        let png = try ImageCoding.png(scaled)
        #expect(png.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
    }
}
