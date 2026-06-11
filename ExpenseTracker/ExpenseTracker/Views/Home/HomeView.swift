import SwiftUI
import Charts

struct HomeView: View {
    @StateObject private var vm = DashboardViewModel()
    @ObservedObject private var sync = SyncService.shared
    @State private var showAddExpense = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    MonthlySummaryCard(vm: vm)
                    if !vm.categoryTotals.isEmpty {
                        CategoryChartCard(totals: vm.categoryTotals)
                    }
                    RecentTransactionsList(expenses: vm.recentExpenses)
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Início")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SyncStatusIndicator(status: sync.status)
                }
                ToolbarItem(placement: .topBarLeading) {
                    if let date = sync.lastSyncDate {
                        Text(date, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .refreshable { vm.reload() }
        }
        .sheet(isPresented: $showAddExpense) {
            AddExpenseView()
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                showAddExpense = true
            } label: {
                Label("Nova Despesa", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
            .background(.ultraThinMaterial)
        }
    }
}

struct MonthlySummaryCard: View {
    @ObservedObject var vm: DashboardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Date().monthYearString.capitalized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(CurrencyFormatter.string(from: vm.monthlyTotal))
                        .font(.title).fontWeight(.bold)
                }
                Spacer()
                if let top = vm.topCategory {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Top categoria")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Label(top.rawValue, systemImage: top.icon)
                            .font(.caption)
                            .foregroundStyle(top.color)
                    }
                }
            }

            if let budget = vm.overallBudget, budget > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Orçamento")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        let remaining = vm.budgetRemaining ?? 0
                        Text(remaining >= 0
                             ? "\(CurrencyFormatter.string(from: remaining)) restante"
                             : "\(CurrencyFormatter.string(from: abs(remaining))) acima")
                            .font(.caption)
                            .foregroundStyle(remaining >= 0 ? .green : .red)
                    }
                    ProgressView(value: vm.monthlyTotal, total: budget)
                        .tint(vm.monthlyTotal > budget ? .red : .accentColor)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct CategoryChartCard: View {
    let totals: [CategoryTotal]
    @State private var chartStyle: ChartStyle = .donut

    enum ChartStyle { case donut, bar }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Gastos por Categoria")
                    .font(.headline)
                Spacer()
                Picker("", selection: $chartStyle) {
                    Image(systemName: "chart.pie").tag(ChartStyle.donut)
                    Image(systemName: "chart.bar").tag(ChartStyle.bar)
                }
                .pickerStyle(.segmented)
                .frame(width: 80)
            }

            if chartStyle == .donut {
                DonutChart(totals: totals).frame(height: 200)
            } else {
                BarChart(totals: totals).frame(height: 200)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct DonutChart: View {
    let totals: [CategoryTotal]

    var body: some View {
        Chart(totals) { item in
            SectorMark(
                angle: .value("Total", item.total),
                innerRadius: .ratio(0.55),
                angularInset: 2
            )
            .foregroundStyle(item.category.color)
            .cornerRadius(4)
        }
        .chartLegend(alignment: .trailing) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(totals.prefix(5)) { item in
                    HStack(spacing: 6) {
                        Circle().fill(item.category.color).frame(width: 8, height: 8)
                        Text(item.category.rawValue).font(.caption2).lineLimit(1)
                    }
                }
            }
        }
    }
}

struct BarChart: View {
    let totals: [CategoryTotal]

    var body: some View {
        Chart(totals) { item in
            BarMark(
                x: .value("Categoria", String(item.category.rawValue.prefix(4))),
                y: .value("Total", item.total)
            )
            .foregroundStyle(item.category.color)
            .cornerRadius(4)
        }
        .chartYAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(CurrencyFormatter.string(from: v))
                            .font(.caption2)
                    }
                }
            }
        }
    }
}

struct RecentTransactionsList: View {
    let expenses: [Expense]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Transações Recentes")
                    .font(.headline)
                Spacer()
                NavigationLink("Ver todas") {
                    HistoryView()
                }
                .font(.caption)
            }

            if expenses.isEmpty {
                EmptyStateView(title: "Sem transações", icon: "tray")
                    .padding(.vertical)
            } else {
                ForEach(Array(expenses.enumerated()), id: \.element.objectID) { index, expense in
                    ExpenseRowView(expense: expense)
                    if index < expenses.count - 1 {
                        Divider().padding(.leading, 54)
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct EmptyStateView: View {
    let title: String
    let icon: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
