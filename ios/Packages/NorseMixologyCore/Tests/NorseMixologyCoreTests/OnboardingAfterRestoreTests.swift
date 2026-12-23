import XCTest
@testable import NorseMixologyCore

/// A backup opened during the first run (spec §8): what is left to ask.
final class OnboardingAfterRestoreTests: XCTestCase {
    func testAProfileAndAPantryCloseOnboarding() {
        let result = restored(tasteProfile: true, pantryAdded: 2)

        XCTAssertEqual(OnboardingAfterRestore.after(result, isShowingPantryStep: false), .close)
    }

    /// Continue on the pantry step would save its own selection over the restored one.
    func testAPantryClosesOnboardingWhileThePantryStepIsShowing() {
        let result = restored(tasteProfile: false, pantryAdded: 1)

        XCTAssertEqual(OnboardingAfterRestore.after(result, isShowingPantryStep: true), .close)
    }

    func testAProfileAloneMovesOnToThePantryStep() {
        let result = restored(tasteProfile: true, pantryAdded: 0)

        XCTAssertEqual(OnboardingAfterRestore.after(result, isShowingPantryStep: false), .showPantryStep)
        // Already there, so this changes nothing: the pantry is still to be asked.
        XCTAssertEqual(OnboardingAfterRestore.after(result, isShowingPantryStep: true), .showPantryStep)
    }

    /// The quiz still needs answers; the pantry step reads the restored staples when it appears.
    func testAPantryAloneLeavesTheQuizUp() {
        let result = restored(tasteProfile: false, pantryAdded: 2)

        XCTAssertEqual(OnboardingAfterRestore.after(result, isShowingPantryStep: false), .unchanged)
    }

    private func restored(tasteProfile: Bool, pantryAdded: Int) -> RestoreResult {
        var result = RestoreResult()
        result.tasteProfileRestored = tasteProfile
        result.pantryAdded = pantryAdded
        return result
    }
}
