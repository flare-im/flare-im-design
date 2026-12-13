import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// FlareGroupDetail member intents carry the target state; transferring ownership confirms through
/// the app's FlareFeedback when a host is installed (FR-028), while removing a member and leaving /
/// dissolving are emitted as tapped for the host to confirm.
final class GroupDetailIntentTests: XCTestCase {
    private let ann = Contact(id: "u2", name: "Ann")
    private let bob = Contact(id: "u3", name: "Bob")

    private let everything = FlareMemberActions(canRemove: true, canMute: true, canChangeRole: true, canTransferOwner: true)

    /// The viewer owns the group: the host's permission source answered everything for both members.
    private func model() -> FlareGroupDetailModel {
        FlareGroupDetailModel(groupId: "g1", name: "Design", memberCount: 3,
                              members: [Contact(id: "me", name: "Me"), ann, bob], ownerId: "me",
                              adminIds: ["u2"], mutedIds: ["u3"],
                              capabilities: FlareGroupCapabilities(canManageInfo: true, canManageJoinSettings: true,
                                                                   canManageJoinRequests: true, canInvite: true,
                                                                   canDissolve: true),
                              memberActions: ["u2": everything, "u3": everything])
    }

    func testMemberIntentsOfferTheOppositeOfTheCurrentState() {
        let detail = model()
        // Ann is an admin who can talk: the buttons offer "unset admin" and "mute".
        XCTAssertEqual(FlareGroupDetail.memberIntentTargets("u2", in: detail).admin, false)
        XCTAssertEqual(FlareGroupDetail.memberIntentTargets("u2", in: detail).muted, true)
        // Bob is a muted member: "set admin" and "unmute".
        XCTAssertEqual(FlareGroupDetail.memberIntentTargets("u3", in: detail).admin, true)
        XCTAssertEqual(FlareGroupDetail.memberIntentTargets("u3", in: detail).muted, false)
    }

    func testDiscoverabilityDefaultsPrivateAndUsesTheSharedString() {
        XCTAssertFalse(model().discoverable)
        XCTAssertEqual(FlareGroupDetailLabels().resolve(FlareStrings()).discoverable,
                       FlareStrings().groupDetailDiscoverable)
    }

    @MainActor
    func testFriendOnlyMemberOffersAWorkingIntentOnlyWithPermissionAndHandler() throws {
        var m = model()
        m.memberActions = [ann.id: FlareMemberActions(canRequestFriend: true), bob.id: .none]
        var requested: [String] = []
        let detail = FlareGroupDetail(model: m, onRequestFriend: { requested.append($0) })
        XCTAssertTrue(FlareGroupDetail.memberCanRequestFriend(ann.id, in: m, hasHandler: true))
        XCTAssertTrue(groupDetailMemberActions(model: m, memberId: ann.id).isEmpty, "friend-only does not need management rights")
        let dialog = try AnyView(detail.memberActionButtons(for: ann)).inspect()
        try dialog.find(button: FlareStrings().groupDetailRequestFriend).tap()
        XCTAssertEqual(requested, [ann.id])
        XCTAssertThrowsError(try AnyView(detail.memberActionButtons(for: bob)).inspect().find(button: FlareStrings().groupDetailRequestFriend))
        XCTAssertThrowsError(try AnyView(FlareGroupDetail(model: m).memberActionButtons(for: ann)).inspect().find(button: FlareStrings().groupDetailRequestFriend))
        XCTAssertFalse(FlareGroupDetail.memberCanRequestFriend(ann.id, in: m, hasHandler: false))
        XCTAssertFalse(FlareGroupDetail.memberCanRequestFriend("missing", in: m, hasHandler: true))
        XCTAssertFalse(FlareGroupDetail.memberCanRequestFriend(ann.id, in: nil, hasHandler: true))
    }

    func testTransferConfirmationCopyNamesTheStepAndTheMember() {
        let copy = FlareGroupDetailLabels().resolve(FlareStrings())
        let transfer = FlareGroupDetail.transferOptions(ann, copy: copy, onTransferOwner: nil)
        XCTAssertEqual(transfer.title, copy.transferOwner)
        XCTAssertEqual(transfer.confirmText, copy.transferOwner)
        XCTAssertEqual(transfer.description, "确定把群主转让给「Ann」？转让后你将成为普通成员，此操作不可撤销。")

        let member = Contact(id: "u4", name: "林夏")
        let english = FlareGroupDetailLabels().resolve(.english)
        let options = FlareGroupDetail.transferOptions(member, copy: english, onTransferOwner: nil)
        XCTAssertEqual(options.description,
                       "Transfer group ownership to \"林夏\"? You'll become a regular member. This can't be undone.")
    }

    func testHostTransferTemplateInsertsTheNameLiterally() {
        let labels = FlareGroupDetailLabels(transferConfirm: "100% → {name}").resolve(.english)
        XCTAssertEqual(labels.transferDescription(for: "Ann {name}"), "100% → Ann {name}")
    }

    @MainActor
    func testTransferConfirmsThroughTheFeedbackHostBeforeEmitting() async {
        let copy = FlareGroupDetailLabels().resolve(FlareStrings())
        let feedback = FlareFeedback(announce: { _ in })
        var transferred: [String] = []
        let options = FlareGroupDetail.transferOptions(ann, copy: copy, onTransferOwner: { transferred.append($0) })
        XCTAssertTrue(FlareGroupDetail.confirm(options, through: feedback))
        for _ in 0..<1_000 where feedback.confirmRequest == nil { await Task.yield() }
        XCTAssertEqual(feedback.confirmRequest?.options.title, copy.transferOwner)
        XCTAssertTrue(transferred.isEmpty, "nothing is emitted before the user confirms")
        await feedback.accept()
        XCTAssertEqual(transferred, ["u2"])
        // Cancelling emits nothing.
        XCTAssertTrue(FlareGroupDetail.confirm(options, through: feedback))
        for _ in 0..<1_000 where feedback.confirmRequest == nil { await Task.yield() }
        feedback.cancel()
        XCTAssertEqual(transferred, ["u2"])
        // Without a host the view falls back to its own confirmation sheet.
        XCTAssertFalse(FlareGroupDetail.confirm(options, through: nil))
    }

    @MainActor
    func testRemovingAMemberAndLeavingAreEmittedAsTapped() throws {
        let copy = FlareGroupDetailLabels().resolve(FlareStrings())
        var intents: [String] = []
        let detail = FlareGroupDetail(model: model(),
                                      onTransferOwner: { intents.append("transfer \($0)") },
                                      onRemoveMember: { intents.append("remove \($0)") },
                                      onLeave: { intents.append("leave") })
        let memberDialog = try AnyView(detail.memberActionButtons(for: bob)).inspect()
        // Transferring ownership asks first (no feedback host here: the view's own confirmation sheet).
        try memberDialog.find(button: copy.transferOwner).tap()
        XCTAssertEqual(intents, [])
        // Removing is the host's to confirm: the tap is the intent.
        try memberDialog.find(button: copy.removeMember).tap()
        XCTAssertEqual(intents, ["remove u3"])
        // So is dissolving (the owner's footer action).
        try detail.inspect().find(button: copy.dissolve).tap()
        XCTAssertEqual(intents, ["remove u3", "leave"])
    }

    @MainActor
    func testGroupDetailBuildsWithTargetStateIntents() {
        var intents: [String] = []
        _ = FlareGroupDetail(model: model(),
                             onPromoteMember: { id, admin in intents.append("\(id) admin \(admin)") },
                             onMuteMember: { id, muted in intents.append("\(id) muted \(muted)") },
                             onRemoveMember: { intents.append("remove \($0)") }).body
        XCTAssertTrue(intents.isEmpty)
    }
}
