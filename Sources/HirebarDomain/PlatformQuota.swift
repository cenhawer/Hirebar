import Foundation

public struct PlatformQuota: Codable, Sendable {
    public var restantes: Int?
    public var total: Int?
    public var renueva: String?
    public var revisado: String?

    public init(restantes: Int? = nil, total: Int? = nil, renueva: String? = nil, revisado: String? = nil) {
        self.restantes = restantes
        self.total = total
        self.renueva = renueva
        self.revisado = revisado
    }
}
