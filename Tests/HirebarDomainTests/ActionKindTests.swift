import HirebarDomain
import XCTest

@testable import HirebarDomain

final class ActionKindTests: XCTestCase {
    func testMessagesThePersonReadsBeforeApprovingRequireApprovedText() {
        XCTAssertEqual(
            Set(ActionKind.allCases.filter(\.requiresApprovedText)), [.sendEmail, .draftEmail, .sendFollowUp, .replyToClient])
    }

    func testClientRepliesAlwaysNeedApproval() {
        XCTAssertEqual(Set(ActionKind.allCases.filter(\.alwaysNeedsApproval)), [.replyToClient])
    }

    func testPublishingNeedsTheStandingConsentOfAutoPublish() {
        XCTAssertEqual(Set(ActionKind.allCases.filter(\.needsStandingConsent)), [.publish])
    }

    func testAutomaticSendingOnlyCoversMessagesToPreviousContacts() {
        XCTAssertEqual(Set(ActionKind.allCases.filter(\.requiresPriorContact)), [.sendFollowUp, .sendEmail])
    }
}
