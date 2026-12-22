import SwiftUI
import UIKit

/// The system share sheet ("Save to Files", AirDrop, …) for a file, shown as a SwiftUI sheet.
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    /// False when the user closed the sheet without saving or sharing.
    let onComplete: (_ completed: Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in onComplete(completed) }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
