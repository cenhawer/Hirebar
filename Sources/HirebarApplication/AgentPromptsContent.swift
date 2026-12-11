import HirebarDomain

extension AgentPrompts {
    func clientSignaturePresentation(owner: String) -> String {
        let signature = stores.profile.clientSignature()
        guard !signature.isEmpty else {
            return "No hay marca ni web configuradas en Ajustes: preséntate como \(owner), sin marca ni web."
        }
        let brand = signature.brand.isEmpty ? "(sin marca: preséntate como \(owner))" : signature.brand
        let web = signature.web.isEmpty ? "(sin web: no la menciones)" : signature.web
        return "Marca: \(brand). Web: \(web)."
    }

    func accountSheet(_ account: ContentAccount) -> String {
        let palette = account.palette
        let name = account.name.trimmingCharacters(in: .whitespaces)
        return """
            Cuenta: \(account.id)
            Carpeta: \(account.relativeFolder)/ (borrador.md, laminas/, temas.md)
            Redes:
            \(networkLines(account))
            Nombre que firma las imágenes: \(name.isEmpty ? "(sin nombre: no pongas firma)" : name)
            Línea bajo el nombre: \(account.tagline.isEmpty ? "(ninguna)" : account.tagline)
            De qué habla y para quién: \(account.focus)
            Paleta: fondo \(palette.background), superficie \(palette.surface), acento \(palette.accent), \
            texto \(palette.text), texto secundario \(palette.muted)
            Estilo de las imágenes: \(account.style)
            Video corto: \(Self.videoLine(account))
            """
    }

    func networkLines(_ account: ContentAccount) -> String {
        let lines = account.publishingNetworks.map {
            "- \(networks.title(of: $0.network)): \($0.handle) (\(networks.profileURL(of: $0.network, handle: $0.handle)))"
        }
        return lines.isEmpty ? "- (ninguna red con usuario)" : lines.joined(separator: "\n")
    }

    func approval(_ account: ContentAccount, owner: String) -> String {
        account.autoPublish ? "termine de prepararla (la cuenta tiene \"Publicar solo\")" : "\(owner) la apruebe desde Telegram"
    }

    static func videoLine(_ account: ContentAccount) -> String {
        guard account.video else { return "no" }
        let captions =
            account.captions
            ? "sí desde la escena 2 (deja libre su franja); la escena 1 no lleva subtítulos"
            : "no (el texto clave va animado dentro de cada escena)"
        return "SÍ. Además del carrusel, prepara un Short narrado con la voz de la persona (sección 5 de tus instrucciones) en "
            + "\(account.relativeFolder)/video/. Es un video ANIMADO e independiente, pensado para ganar audiencia, NO una copia "
            + "del carrusel. Subtítulos de Hirebar: \(captions)."
    }
}
