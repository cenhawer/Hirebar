import Foundation
import HirebarDomain

struct EditableSkill: Identifiable {
    let id = UUID()
    var skill: Skill
}

struct EditableAccount: Identifiable {
    let id = UUID()
    var account: ContentAccount
}

struct EditableTemplate: Identifiable {
    let id = UUID()
    var template: ContentTemplate
}

struct DayOption: Identifiable {
    let id: String
    let title: String
}

struct InstructionFile: Identifiable {
    var id: String { name }
    let name: String
    var text: String
    var existedOnDisk: Bool
}
