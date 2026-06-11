import Foundation
import CoreData

final class CoreDataManager {
    static let shared = CoreDataManager()

    let container: NSPersistentContainer

    var context: NSManagedObjectContext { container.viewContext }

    private init() {
        container = NSPersistentContainer(name: "ExpenseTracker")
        container.loadPersistentStores { _, error in
            if let error {
                fatalError("Core Data failed to load: \(error.localizedDescription)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    func save() {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            context.rollback()
        }
    }

    // MARK: - Expense CRUD

    @discardableResult
    func createExpense(amount: Double, category: ExpenseCategory, description: String, date: Date) -> Expense {
        let expense = Expense(context: context)
        expense.id = UUID()
        expense.amount = amount
        expense.category = category.rawValue
        expense.descriptionText = description
        expense.date = date
        expense.createdAt = Date()
        expense.isSynced = false
        save()

        enqueueSyncItem(expenseId: expense.id!, operation: "append")
        return expense
    }

    func deleteExpense(_ expense: Expense) {
        context.delete(expense)
        save()
    }

    func fetchExpenses(predicate: NSPredicate? = nil) -> [Expense] {
        let request = Expense.fetchRequest(predicate: predicate)
        return (try? context.fetch(request)) ?? []
    }

    func expensesForCurrentMonth() -> [Expense] {
        let now = Date()
        let start = now.startOfMonth
        let end = now.endOfMonth
        let predicate = NSPredicate(format: "date >= %@ AND date < %@", start as NSDate, end as NSDate)
        return fetchExpenses(predicate: predicate)
    }

    // MARK: - Budget CRUD

    func budget(for category: String?, month: Date) -> Budget? {
        var format = "month >= %@ AND month < %@"
        var args: [Any] = [month.startOfMonth as NSDate, month.endOfMonth as NSDate]
        if let category {
            format += " AND category == %@"
            args.append(category)
        } else {
            format += " AND category == nil"
        }
        let predicate = NSPredicate(format: format, argumentArray: args)
        let request = NSFetchRequest<Budget>(entityName: "Budget")
        request.predicate = predicate
        request.fetchLimit = 1
        return (try? context.fetch(request))?.first
    }

    func setBudget(amount: Double, category: String?, month: Date) {
        let existing = budget(for: category, month: month)
        let b = existing ?? Budget(context: context)
        if existing == nil {
            b.id = UUID()
            b.month = month.startOfMonth
            b.category = category
        }
        b.monthlyLimit = amount
        save()
    }

    func allBudgets(for month: Date) -> [Budget] {
        let predicate = NSPredicate(format: "month >= %@ AND month < %@",
                                   month.startOfMonth as NSDate,
                                   month.endOfMonth as NSDate)
        let request = NSFetchRequest<Budget>(entityName: "Budget")
        request.predicate = predicate
        return (try? context.fetch(request)) ?? []
    }

    // MARK: - Sync Queue

    func enqueueSyncItem(expenseId: UUID, operation: String) {
        let item = SyncQueueItem(context: context)
        item.id = UUID()
        item.expenseId = expenseId
        item.operation = operation
        item.createdAt = Date()
        item.retryCount = 0
        save()
    }

    func pendingSyncItems() -> [SyncQueueItem] {
        let request = NSFetchRequest<SyncQueueItem>(entityName: "SyncQueueItem")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \SyncQueueItem.createdAt, ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    func deleteSyncItem(_ item: SyncQueueItem) {
        context.delete(item)
        save()
    }

    func markExpenseSynced(_ expenseId: UUID) {
        let predicate = NSPredicate(format: "id == %@", expenseId as CVarArg)
        let expenses = fetchExpenses(predicate: predicate)
        expenses.forEach { $0.isSynced = true }
        save()
    }

    // MARK: - Seed Data

    func seedDataIfNeeded() {
        let count = fetchExpenses().count
        guard count == 0 else { return }

        let calendar = Calendar.current
        let now = Date()
        let twoMonthsAgo = calendar.date(byAdding: .month, value: -2, to: now)!
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: now)!

        let seeds: [(Double, ExpenseCategory, String, Date)] = [
            (42.50, .food, "Almoço restaurante", calendar.date(byAdding: .day, value: -1, to: now)!),
            (8.90, .transport, "Uber para reunião", calendar.date(byAdding: .day, value: -2, to: now)!),
            (1850.00, .housing, "Aluguel", calendar.date(byAdding: .day, value: -3, to: now)!),
            (29.90, .entertainment, "Netflix", calendar.date(byAdding: .day, value: -5, to: now)!),
            (120.00, .health, "Farmácia", calendar.date(byAdding: .day, value: -6, to: now)!),
            (65.00, .food, "Supermercado", calendar.date(byAdding: .day, value: -8, to: now)!),
            (15.00, .transport, "Gasolina", calendar.date(byAdding: .day, value: -10, to: now)!),
            (199.90, .shopping, "Camiseta loja", calendar.date(byAdding: .day, value: -12, to: now)!),
            (500.00, .investment, "Aporte mensal", lastMonth),
            (72.00, .food, "Jantar fora", lastMonth),
            (33.50, .transport, "Táxi aeroporto", lastMonth),
            (1850.00, .housing, "Aluguel", lastMonth),
            (89.00, .education, "Curso online", lastMonth),
            (45.00, .health, "Consulta médica", lastMonth),
            (220.00, .shopping, "Tênis esportivo", twoMonthsAgo),
            (500.00, .investment, "Aporte mensal", twoMonthsAgo),
            (1850.00, .housing, "Aluguel", twoMonthsAgo),
            (55.00, .food, "Delivery pizza", twoMonthsAgo),
            (18.00, .entertainment, "Cinema", twoMonthsAgo),
            (300.00, .health, "Plano de saúde", twoMonthsAgo)
        ]

        for (amount, category, desc, date) in seeds {
            let e = Expense(context: context)
            e.id = UUID()
            e.amount = amount
            e.category = category.rawValue
            e.descriptionText = desc
            e.date = date
            e.createdAt = date
            e.isSynced = false
        }
        save()
    }
}
