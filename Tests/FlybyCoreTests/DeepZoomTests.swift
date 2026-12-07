import Foundation
import Testing
@testable import FlybyCore

@Suite struct DeepZoomTests {
    let manifestURL = URL(string: "https://stsci-opo.org/STScI-X/manifest.dzi")!
    let manifest = """
    <?xml version="1.0" encoding="UTF-8"?>
    <Image xmlns="http://schemas.microsoft.com/deepzoom/2008" Format="jpg" Overlap="1" TileSize="256">
      <Size Height="107819" Width="97501"/>
    </Image>
    """

    @Test func parsesManifest() throws {
        let image = try DeepZoomImage.parse(Data(manifest.utf8), manifestURL: manifestURL)
        #expect(image.width == 97501 && image.height == 107819)
        #expect(image.tileSize == 256 && image.overlap == 1 && image.format == "jpg")
    }

    @Test func levels() throws {
        let image = try DeepZoomImage.parse(Data(manifest.utf8), manifestURL: manifestURL)
        #expect(image.maxLevel == 17)  // 2^17 = 131072 ≥ 107819
        #expect(image.size(atLevel: 17) == (97501, 107819))
        #expect(image.size(atLevel: 0) == (1, 1))
        #expect(image.tileCount(atLevel: 17) == (381, 422))
    }

    @Test func tileURL() throws {
        let image = try DeepZoomImage.parse(Data(manifest.utf8), manifestURL: manifestURL)
        #expect(image.tileURL(level: 12, column: 3, row: 4).absoluteString
            == "https://stsci-opo.org/STScI-X/manifest_files/12/3_4.jpg")
    }
}
