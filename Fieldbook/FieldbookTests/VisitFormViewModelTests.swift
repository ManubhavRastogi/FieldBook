import Foundation
import XCTest
@testable import Fieldbook

final class VisitFormViewModelTests: XCTestCase {
    @MainActor
    private func makeSUT(shop: String = "", outcome: String = "") -> (VisitFormViewModel, SaveSpy) {
        let spy = SaveSpy()
        let model = VisitFormViewModel(saveVisit: spy.save)
        model.shop = shop
        model.outcome = outcome
        return (model, spy)
    }

    // MARK: - Save eligibility

    @MainActor
    func test_init_emptyForm_disablesSaveAndAllowsDismissal() async {
        let (sut, _) = makeSUT()

        XCTAssertFalse(sut.canSave)
        XCTAssertFalse(sut.hasUnsavedChanges)
        XCTAssertNil(sut.error)
    }

    @MainActor
    func test_save_missingShop_rejectsEmptyAndWhitespaceOnlyNames() async {
        let (sut, spy) = makeSUT(outcome: "No order")

        for name in ["", "  ", "\t\n "] {
            sut.shop = name
            XCTAssertFalse(sut.canSave)
            XCTAssertFalse(sut.save())
        }
        XCTAssertTrue(spy.calls.isEmpty)
    }

    @MainActor
    func test_save_missingOutcome_skipsWrite() async {
        let (sut, spy) = makeSUT(shop: "Corner shop")

        XCTAssertFalse(sut.canSave)
        XCTAssertFalse(sut.save())
        XCTAssertTrue(spy.calls.isEmpty)
    }

    @MainActor
    func test_save_photoLoading_blocksWriteUntilLoadingEnds() async {
        let (sut, spy) = makeSUT(shop: "Corner shop", outcome: "Order placed")

        sut.isLoadingPhoto = true
        XCTAssertFalse(sut.canSave)
        XCTAssertFalse(sut.save())
        XCTAssertTrue(spy.calls.isEmpty)

        sut.isLoadingPhoto = false
        XCTAssertTrue(sut.canSave)
    }

    // MARK: - Discard confirmation

    @MainActor
    func test_hasUnsavedChanges_singleFieldEdited_requiresConfirmationUntilCleared() async {
        let (sut, _) = makeSUT()

        sut.shop = "Corner shop"
        XCTAssertTrue(sut.hasUnsavedChanges)
        sut.shop = ""
        sut.outcome = "Shop closed"
        XCTAssertTrue(sut.hasUnsavedChanges)
        sut.outcome = ""
        sut.note = "Return Friday"
        XCTAssertTrue(sut.hasUnsavedChanges)
        sut.note = ""
        XCTAssertFalse(sut.hasUnsavedChanges)
    }

    @MainActor
    func test_hasUnsavedChanges_photoOnly_protectsLoadingAndSelectedPhoto() async {
        let (sut, _) = makeSUT()

        sut.isLoadingPhoto = true
        XCTAssertTrue(sut.hasUnsavedChanges)
        sut.isLoadingPhoto = false
        sut.photo = Data([1, 2])
        XCTAssertTrue(sut.hasUnsavedChanges)
        sut.photo = nil
        XCTAssertFalse(sut.hasUnsavedChanges)
    }

    // MARK: - Persistence

    @MainActor
    func test_save_requiredFieldsOnly_savesOnceWithoutNoteOrPhoto() async throws {
        let (sut, spy) = makeSUT(shop: "Corner shop", outcome: "No order")

        XCTAssertTrue(sut.canSave)
        XCTAssertTrue(sut.save())

        XCTAssertEqual(spy.calls.count, 1)
        let saved = try XCTUnwrap(spy.calls.first)
        XCTAssertEqual(saved.note, "")
        XCTAssertNil(saved.photo)
    }

    @MainActor
    func test_save_completeForm_trimsOnlyShopName() async throws {
        let (sut, spy) = makeSUT(shop: "  O'Brien’s दुकान\n", outcome: "Order placed")
        let note = "  Return Friday\nBring samples  "
        let photo = Data([0, 255, 1])
        sut.note = note
        sut.photo = photo

        XCTAssertTrue(sut.save())

        let saved = try XCTUnwrap(spy.calls.first)
        XCTAssertEqual(saved.shop, "O'Brien’s दुकान")
        XCTAssertEqual(saved.outcome, "Order placed")
        XCTAssertEqual(saved.note, note)
        XCTAssertEqual(saved.photo, photo)
    }

    @MainActor
    func test_save_storageFailure_preservesDraftAndReportsError() async {
        let (sut, spy) = makeSUT(shop: "Corner shop", outcome: "Follow-up needed")
        sut.note = "Return Friday"
        sut.photo = Data([1, 2])
        spy.failure = .storage

        XCTAssertFalse(sut.save())

        XCTAssertEqual(sut.error, LedgerError.storage.localizedDescription)
        XCTAssertEqual(sut.shop, "Corner shop")
        XCTAssertEqual(sut.outcome, "Follow-up needed")
        XCTAssertEqual(sut.note, "Return Friday")
        XCTAssertEqual(sut.photo, Data([1, 2]))
        XCTAssertTrue(sut.canSave)
    }

    @MainActor
    func test_save_retrySucceeds_clearsPreviousErrorAndAllowsDismissal() async {
        let (sut, spy) = makeSUT(shop: "Corner shop", outcome: "Shop closed")
        spy.failure = .storage
        XCTAssertFalse(sut.save())

        spy.failure = nil
        XCTAssertTrue(sut.save())

        XCTAssertNil(sut.error)
        XCTAssertEqual(spy.calls.count, 2)
    }
}

private final class SaveSpy {
    var failure: LedgerError?
    private(set) var calls: [(shop: String, outcome: String, note: String, photo: Data?)] = []

    func save(shop: String, outcome: String, note: String, photo: Data?) throws {
        calls.append((shop, outcome, note, photo))
        if let failure { throw failure }
    }
}
