import Foundation
import Combine
import CoreData

@MainActor
final class ExpenseViewModel: ObservableObject {
    @Published var amount: String = ""
    @Published var category: ExpenseCategory = .food
    @Published var descriptionText: String = ""
    @Published var date: Date = Date()
    @Published var showSuccessToast: Bool = false
    @Published var errorMessage: String?

    private let coreData = CoreDataManager.shared
    private let sync = SyncService.shared

    func save() -> Bool {
        guard let value = CurrencyFormatter.value(from: amount), value > 0 else {
            errorMessage = "Insira um valor válido."
            return false
        }
        coreData.createExpense(
            amount: value,
            category: category,
            description: descriptionText.trimmingCharacters(in: .whitespaces),
            date: date
        )
        Task { await sync.syncPendingItems() }
        reset()
        showSuccessToast = true
        return true
    }

    func reset() {
        amount = ""
        category = .food
        descriptionText = ""
        date = Date()
        errorMessage = nil
    }
}
