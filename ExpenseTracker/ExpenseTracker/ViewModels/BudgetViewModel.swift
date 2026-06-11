import Foundation
import Combine

struct BudgetEntry: Identifiable {
    let id = UUID()
    let category: ExpenseCategory?
    let label: String
    var limit: Double
    let spent: Double

    var remaining: Double { limit - spent }
    var progress: Double { limit > 0 ? min(spent / limit, 1.0) : 0 }
    var isOverBudget: Bool { spent > limit && limit > 0 }
}

@MainActor
final class BudgetViewModel: ObservableObject {
    @Published private(set) var entries: [BudgetEntry] = []
    @Published var editingLimit: Double = 0
    @Published var editingCategory: ExpenseCategory? = nil
    @Published var showEditor: Bool = false

    private let coreData = CoreDataManager.shared
    private var notificationObserver: Any?

    init() {
        reload()
        notificationObserver = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextDidSave,
            object: nil,
            queue: .main
        ) { [weak self] _ in self?.reload() }
    }

    deinit {
        if let obs = notificationObserver { NotificationCenter.default.removeObserver(obs) }
    }

    func reload() {
        let expenses = coreData.expensesForCurrentMonth()
        var spent: [String: Double] = [:]
        for e in expenses { spent[e.wrappedCategory, default: 0] += e.amount }

        let budgets = coreData.allBudgets(for: Date())
        var budgetMap: [String: Double] = [:]
        for b in budgets {
            if let cat = b.category { budgetMap[cat] = b.monthlyLimit }
        }
        let overallBudget = coreData.budget(for: nil, month: Date())

        var result: [BudgetEntry] = []
        let totalSpent = expenses.reduce(0) { $0 + $1.amount }

        if let overall = overallBudget {
            result.append(BudgetEntry(category: nil, label: "Total Geral", limit: overall.monthlyLimit, spent: totalSpent))
        }

        for cat in ExpenseCategory.allCases {
            let catSpent = spent[cat.rawValue] ?? 0
            let catLimit = budgetMap[cat.rawValue] ?? 0
            result.append(BudgetEntry(category: cat, label: cat.rawValue, limit: catLimit, spent: catSpent))
        }
        entries = result
    }

    func startEditing(entry: BudgetEntry) {
        editingCategory = entry.category
        editingLimit = entry.limit
        showEditor = true
    }

    func saveEditing() {
        coreData.setBudget(amount: editingLimit, category: editingCategory?.rawValue, month: Date())
        showEditor = false
        reload()
    }
}
