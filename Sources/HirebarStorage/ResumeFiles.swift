import CryptoKit
import Foundation
import HirebarApplication
import HirebarDomain

enum ResumeFiles {
    static func attachments(for profile: Profile) -> [ResumeAttachment] {
        profile.cvVariants.compactMap { variant in
            let url = Paths.workspaceFile("\(variant.file).pdf")
            guard let data = try? Data(contentsOf: url) else { return nil }
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            return ResumeAttachment(variant: variant, fileReference: "sha256:\(hash):\(url.path)")
        }
    }
}
