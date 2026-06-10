import Foundation

/// Model lifecycle state shared between the menu, settings, and onboarding.
final class AppState: ObservableObject {
    enum ModelPhase: Equatable {
        case missing
        case downloading(Double)
        case loading
        case ready
        case failed
    }

    @Published var modelPhase: ModelPhase = .missing
}
