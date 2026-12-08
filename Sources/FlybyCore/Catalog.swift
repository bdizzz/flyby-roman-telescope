import Foundation

/// One of the Roman Space Telescope's first images, as a Deep Zoom pyramid on STScI's servers.
public struct CatalogImage: Sendable, Equatable {
    public let id: String
    public let title: String
    public let credit: String

    public var manifestURL: URL {
        URL(string: "https://stsci-opo.org/STScI-\(id)/manifest.dzi")!
    }
}

public enum Catalog {
    /// The six first images that have Deep Zoom pyramids, from
    /// https://science.nasa.gov/mission/roman-space-telescope/first-images/
    /// (Beta Carinae is only an animation, so it isn't here).
    public static let images: [CatalogImage] = [
        CatalogImage(id: "01M8S7KHFSSGZG3Y26GBBRKDS8", title: "Milky Way Core",
                     credit: "NASA, STScI, Caltech/IPAC"),
        CatalogImage(id: "01M8PTVR3M16AVNEX6S6D1HV45", title: "Orion Nebula",
                     credit: "NASA, STScI, Caltech/IPAC"),
        CatalogImage(id: "01M8T3MQVVB82KNJ2RBHKEM0ND", title: "Carina Nebula Complex",
                     credit: "NASA, STScI, Caltech/IPAC"),
        CatalogImage(id: "01M84PD57MCHYM3B4JF4878WPS", title: "Large Magellanic Cloud Core",
                     credit: "NASA, STScI, Caltech/IPAC"),
        CatalogImage(id: "01M89HW1PJ88FH3T7X9EATNR95", title: "Ghostly Galaxy Fornax A",
                     credit: "NASA, STScI, Caltech/IPAC"),
        CatalogImage(id: "01M8G3A09A2C9YBP30DJNDAQNK", title: "Abell 3128 Galaxy Cluster",
                     credit: "NASA, Caltech/IPAC, STScI"),
    ]
}
