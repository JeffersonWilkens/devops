import Foundation
import CoreData

extension Expense {
    var categoryEnum: ExpenseCategory {
        get { ExpenseCategory(rawValue: category ?? "") ?? .other }
        set { category = newValue.rawValue }
    }

    var wrappedId: UUID { id ?? UUID() }
    var wrappedAmount: Double { amount }
    var wrappedCategory: String { category ?? ExpenseCategory.other.rawValue }
    var wrappedDescriptionText: String { descriptionText ?? "" }
    var wrappedDate: Date { date ?? Date() }
    var wrappedCreatedAt: Date { createdAt ?? Date() }

    static func fetchRequest(predicate: NSPredicate? = nil, sortDescriptors: [NSSortDescriptor]? = nil) -> NSFetchRequest<Expense> {
        let request = NSFetchRequest<Expense>(entityName: "Expense")
        request.predicate = predicate
        request.sortDescriptors = sortDescriptors ?? [NSSortDescriptor(keyPath: \Expense.date, ascending: false)]
        return request
    }
}

extension Budget {
    var wrappedId: UUID { id ?? UUID() }
    var wrappedCategory: String { category ?? "" }
    var categoryEnum: ExpenseCategory? { ExpenseCategory(rawValue: wrappedCategory) }
}

extension SyncQueueItem {
    var wrappedId: UUID { id ?? UUID() }
    var wrappedExpenseId: UUID { expenseId ?? UUID() }
    var wrappedOperation: String { operation ?? "append" }
}
