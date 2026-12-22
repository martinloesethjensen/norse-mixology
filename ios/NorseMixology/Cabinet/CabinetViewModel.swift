import Foundation
import SwiftUI
import SwiftData
import UIKit
import NorseMixologyCore

@Observable
final class CabinetViewModel {
    private let modelContext: ModelContext
    private(set) var items: [CabinetItem] = []

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        refresh()
    }

    var isEmpty: Bool { items.isEmpty }

    /// Shelves that hold something, top to bottom, each in name order.
    var shelves: [(shelf: CabinetShelf, items: [CabinetItem])] {
        let grouped = Dictionary(grouping: items) { CabinetShelf(category: $0.category) }
        return CabinetShelf.allCases.compactMap { shelf in
            guard let items = grouped[shelf] else { return nil }
            return (shelf, items.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending })
        }
    }

    func refresh() {
        items = CabinetService.allItems(context: modelContext)
    }

    func contains(styleId: UUID) -> Bool {
        items.contains { $0.ingredientStyleId == styleId }
    }

    func add(_ style: IngredientStyle, taxonomyStore: TaxonomyStore, brand: String? = nil) {
        guard !contains(styleId: style.id) else { return }
        let item = CabinetItem.make(from: style, index: taxonomyStore.index, brand: brand)
        CabinetService.add(item, context: modelContext)
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.35, dampingFraction: 0.7)) {
            refresh()
        }
    }

    /// Adds every style not already owned in one go; returns how many were added.
    @discardableResult
    func addAll(_ styles: [IngredientStyle], taxonomyStore: TaxonomyStore) -> Int {
        let added = CabinetService.addAll(styles, index: taxonomyStore.index, context: modelContext)
        guard added > 0 else { return 0 }
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.35, dampingFraction: 0.7)) {
            refresh()
        }
        return added
    }

    func remove(_ item: CabinetItem) {
        CabinetService.remove(item, context: modelContext)
        refresh()
    }

    func toggleRunningLow(_ item: CabinetItem) {
        item.isRunningLow.toggle()
        try? modelContext.save()
        refresh()
    }
}
