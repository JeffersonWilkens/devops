import Foundation
import CoreData
import Combine

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published var searchText: String = ""
    @Published var selectedCategory: ExpenseCategory? = nil
    @Published var selectedMonth: Date? = nil
    @Published var startDate: Date? = nil
    @Published var endDate: Date? = nil
    @Published private(set) var expenses: [Expense] = []

    private let coreData = CoreDataManager.shared
    private var cancellables = Set<AnyCancellable>()
    private var notificationObserver: Any?

    init() {
        reload()
        notificationObserver = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextDidSave,
            object: nil,
            queue: .main
        ) { [weak self] _ in self?.reload() }

        Publishers.CombineLatest4($searchText, $selectedCategory, $selectedMonth, $startDate)
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)
    }

    deinit {
        if let obs = notificationObserver { NotificationCenter.default.removeObserver(obs) }
    }

    func reload() {
        var predicates: [NSPredicate] = []

        if !searchText.isEmpty {
            predicates.append(NSPredicate(format: "descriptionText CONTAINS[cd] %@ OR category CONTAINS[cd] %@",
                                          searchText, searchText))
        }
        if let cat = selectedCategory {
            predicates.append(NSPredicate(format: "category == %@", cat.rawValue))
        }
        if let month = selectedMonth {
            predicates.append(NSPredicate(format: "date >= %@ AND date < %@",
                                          month.startOfMonth as NSDate,
                                          month.endOfMonth as NSDate))
        }
        if let start = startDate {
            predicates.append(NSPredicate(format: "date >= %@", start as NSDate))
        }
        if let end = endDate {
            predicates.append(NSPredicate(format: "date <= %@", end as NSDate))
        }

        let compound = predicates.isEmpty ? nil : NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        expenses = coreData.fetchExpenses(predicate: compound)
    }

    func delete(_ expense: Expense) {
        coreData.deleteExpense(expense)
    }

    func clearFilters() {
        searchText = ""
        selectedCategory = nil
        selectedMonth = nil
        startDate = nil
        endDate = nil
    }

    var availableMonths: [Date] {
        let all = coreData.fetchExpenses()
        var seen = Set<String>()
        var months: [Date] = []
        let cal = Calendar.current
        for e in all {
            let comps = cal.dateComponents([.year, .month], from: e.wrappedDate)
            let key = "\(comps.year!)-\(comps.month!)"
            if seen.insert(key).inserted {
                months.append(Date.from(year: comps.year!, month: comps.month!))
            }
        }
        return months.sorted(by: >)
    }
}
