import SwiftUI

struct HistoryView: View {
    @StateObject private var vm = HistoryViewModel()
    @State private var showFilterSheet = false

    var body: some View {
        Group {
            if vm.expenses.isEmpty {
                EmptyStateView(
                    title: vm.searchText.isEmpty ? "Nenhuma transação" : "Nenhum resultado para \"\(vm.searchText)\"",
                    icon: vm.searchText.isEmpty ? "tray" : "magnifyingglass"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(groupedMonths, id: \.self) { month in
                        Section(header: monthHeader(month)) {
                            ForEach(groupedExpenses[month] ?? []) { expense in
                                ExpenseRowView(expense: expense)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        Button(role: .destructive) {
                                            vm.delete(expense)
                                        } label: {
                                            Label("Excluir", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Histórico")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $vm.searchText, prompt: "Buscar despesas")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showFilterSheet = true
                } label: {
                    Label("Filtrar", systemImage: vm.hasActiveFilters
                          ? "line.3.horizontal.decrease.circle.fill"
                          : "line.3.horizontal.decrease.circle")
                }
            }
            if vm.hasActiveFilters {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Limpar") { vm.clearFilters() }
                        .foregroundStyle(.red)
                }
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            FilterSheet(vm: vm)
        }
    }

    private var groupedExpenses: [Date: [Expense]] {
        Dictionary(grouping: vm.expenses) { Calendar.current.startOfMonth(for: $0.wrappedDate) }
    }

    private var groupedMonths: [Date] {
        groupedExpenses.keys.sorted(by: >)
    }

    private func monthHeader(_ date: Date) -> some View {
        HStack {
            Text(date.monthYearString.capitalized)
            Spacer()
            let total = (groupedExpenses[date] ?? []).reduce(0) { $0 + $1.amount }
            Text(CurrencyFormatter.string(from: total))
                .fontWeight(.semibold)
        }
    }
}

extension HistoryViewModel {
    var hasActiveFilters: Bool {
        selectedCategory != nil || selectedMonth != nil || startDate != nil || endDate != nil
    }
}

extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        let comps = dateComponents([.year, .month], from: date)
        return self.date(from: comps) ?? date
    }
}

struct FilterSheet: View {
    @ObservedObject var vm: HistoryViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Categoria") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(title: "Todas", isSelected: vm.selectedCategory == nil) {
                                vm.selectedCategory = nil
                            }
                            ForEach(ExpenseCategory.allCases) { cat in
                                FilterChip(title: cat.rawValue, color: cat.color,
                                           isSelected: vm.selectedCategory == cat) {
                                    vm.selectedCategory = (vm.selectedCategory == cat) ? nil : cat
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                }

                Section("Mês") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(title: "Todos", isSelected: vm.selectedMonth == nil) {
                                vm.selectedMonth = nil
                            }
                            ForEach(vm.availableMonths, id: \.self) { month in
                                FilterChip(title: month.monthYearString,
                                           isSelected: vm.selectedMonth == month) {
                                    vm.selectedMonth = (vm.selectedMonth == month) ? nil : month
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                }

                Section("Período customizado") {
                    HStack {
                        Text("De")
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .leading)
                        DatePicker("", selection: Binding(
                            get: { vm.startDate ?? Date() },
                            set: { vm.startDate = $0 }
                        ), displayedComponents: .date)
                        if vm.startDate != nil {
                            Button { vm.startDate = nil } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    HStack {
                        Text("Até")
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .leading)
                        DatePicker("", selection: Binding(
                            get: { vm.endDate ?? Date() },
                            set: { vm.endDate = $0 }
                        ), displayedComponents: .date)
                        if vm.endDate != nil {
                            Button { vm.endDate = nil } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Filtros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") { dismiss() }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Limpar tudo") {
                        vm.clearFilters()
                        dismiss()
                    }
                    .foregroundStyle(.red)
                }
            }
        }
    }
}

struct FilterChip: View {
    let title: String
    var color: Color = .accentColor
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? color : color.opacity(0.1), in: Capsule())
                .foregroundStyle(isSelected ? .white : color)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.2), value: isSelected)
    }
}
