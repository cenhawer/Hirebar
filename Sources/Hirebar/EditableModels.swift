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
