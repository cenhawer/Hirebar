import Foundation

public struct ClientSignature: Equatable, Sendable {
    public var name = ""
    public var brand = ""
    public var web = ""
    public var contact = ""

    public init(name: String = "", brand: String = "", web: String = "", contact: String = "") {
        self.name = name
        self.brand = brand
        self.web = web
        self.contact = contact
    }

    public var isEmpty: Bool { [name, brand, web, contact].allSatisfy(\.isEmpty) }
}
