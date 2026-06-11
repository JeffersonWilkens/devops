import Foundation
import Combine
import CoreData

struct CategoryTotal: Identifiable {
    let id = UUID()
    let category: ExpenseCategory
    let total: Double
}

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var monthlyTotal: Double = 0
    @Published private(set) var categoryTotals: [CategoryTotal] = []
    @Published private(set) var recentExpenses: [Expense] = []
    @Published private(set) var overallBudget: Double? = nil
    @Published private(set) var budgetRemaining: Double? = nil
    @Published private(set) var topCategory: ExpenseCategory? = nil

    private let coreData = CoreDataManager.shared
    private var notificationObserver: Any?

    init() {
        reload()
        notificationObserver = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextDidSave,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reload()
        }
    }

    deinit {
        if let obs = notificationObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    func reload() {
        let expenses = coreData.expensesForCurrentMonth()
        monthlyTotal = expenses.reduce(0) { $0 + $1.amount }

        var totals: [String: Double] = [:]
        for e in expenses {
            totals[e.wrappedCategory, default: 0] += e.amount
        }
        categoryTotals = totals.compactMap { key, value in
            guard let cat = ExpenseCategory(rawValue: key) else { return nil }
            return CategoryTotal(category: cat, total: value)
        }.sorted { $0.total > $1.total }

        topCategory = categoryTotals.first?.category

        let all = coreData.fetchExpenses()
        recentExpenses = Array(all.prefix(10))

        let budget = coreData.budget(for: nil, month: Date())
        overallBudget = budget?.monthlyLimit
        if let limit = budget?.monthlyLimit {
            budgetRemaining = limit - monthlyTotal
        } else {
            budgetRemaining = nil
        }
    }
}
