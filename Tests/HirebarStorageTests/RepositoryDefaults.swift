import Foundation
import HirebarApplication
import HirebarDomain

enum RepositoryDefaults {
    static let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Resources")

    static let retention: RetentionPolicy = {
        guard let policy = try? RetentionPolicy.decode(Data(contentsOf: resources.appendingPathComponent("retencion.json"))) else {
            fatalError("Resources/retencion.json no se pudo leer")
        }
        return policy
    }()

    static let searchProfile: SearchProfile = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/perfil-busqueda.json")
        guard let data = try? Data(contentsOf: url), let profile = try? SearchProfile.decode(data, over: nil) else {
            fatalError("Resources/perfil-busqueda.json no se pudo leer")
        }
        return profile
    }()

    static let motor: EnginePolicy = {
        guard let policy = try? EnginePolicy.decode(Data(contentsOf: resources.appendingPathComponent("motor.json"))) else {
            fatalError("Resources/motor.json no se pudo leer")
        }
        return policy
    }()

    static let networks: NetworkCatalog = {
        guard let catalog = try? NetworkCatalog.decode(Data(contentsOf: resources.appendingPathComponent("redes.json"))) else {
            fatalError("Resources/redes.json no se pudo leer")
        }
        return catalog
    }()
}
