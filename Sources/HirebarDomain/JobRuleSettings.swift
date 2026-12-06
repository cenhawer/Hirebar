import Foundation

public struct JobRuleSettings: Codable, Sendable {
    public var shadowDays: Int
    public var shadowSample: Int
    public var maxAgeDays: Int
    public var maxApplicants: Int
    public var englishMentions: [String]
    public var englishWaivers: [String]
    public var presenceRequired: [String]
    public var infraOnly: [String]
    public var negations: [String]
    public var companyTenure: [String]
    public var tenureWindow: Int

    public init(
        shadowDays: Int, shadowSample: Int, maxAgeDays: Int, maxApplicants: Int, englishMentions: [String], englishWaivers: [String],
        presenceRequired: [String], infraOnly: [String], negations: [String] = [], companyTenure: [String] = [],
        tenureWindow: Int = 0
    ) {
        self.shadowDays = shadowDays
        self.shadowSample = shadowSample
        self.maxAgeDays = maxAgeDays
        self.maxApplicants = maxApplicants
        self.englishMentions = englishMentions
        self.englishWaivers = englishWaivers
        self.presenceRequired = presenceRequired
        self.infraOnly = infraOnly
        self.negations = negations
        self.companyTenure = companyTenure
        self.tenureWindow = tenureWindow
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shadowDays = try container.decode(Int.self, forKey: .shadowDays)
        shadowSample = try container.decode(Int.self, forKey: .shadowSample)
        maxAgeDays = try container.decode(Int.self, forKey: .maxAgeDays)
        maxApplicants = try container.decode(Int.self, forKey: .maxApplicants)
        englishMentions = try container.decode([String].self, forKey: .englishMentions)
        englishWaivers = try container.decode([String].self, forKey: .englishWaivers)
        presenceRequired = try container.decode([String].self, forKey: .presenceRequired)
        infraOnly = try container.decode([String].self, forKey: .infraOnly)
        negations = try container.decodeIfPresent([String].self, forKey: .negations) ?? []
        companyTenure = try container.decodeIfPresent([String].self, forKey: .companyTenure) ?? []
        tenureWindow = try container.decodeIfPresent(Int.self, forKey: .tenureWindow) ?? 0
    }
}
