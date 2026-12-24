/// What the first run does when a restore finishes while it is on screen (spec §8),
/// so it neither asks for what the backup brought nor saves over it.
public enum OnboardingAfterRestore: Equatable, Sendable {
    /// Nothing left to ask.
    case close
    /// The quiz is answered by the restored profile; the pantry is still to be asked.
    case showPantryStep
    case unchanged

    public static func after(_ result: RestoreResult, isShowingPantryStep: Bool) -> Self {
        // The pantry step would save its own selection over restored staples.
        if result.pantryAdded > 0 && (result.tasteProfileRestored || isShowingPantryStep) { return .close }
        return result.tasteProfileRestored ? .showPantryStep : .unchanged
    }
}
