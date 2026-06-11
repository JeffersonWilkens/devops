import SwiftUI

struct BudgetView: View {
    @StateObject private var vm = BudgetViewModel()

    var body: some View {
        List {
            Section {
                ForEach(vm.entries) { entry in
                    BudgetRowView(entry: entry) {
                        vm.startEditing(entry: entry)
                    }
                }
            } header: {
                Text(Date().monthYearString.capitalized)
            } footer: {
                Text("Toque em uma linha para definir ou editar o orçamento.")
                    .font(.caption)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Orçamentos")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $vm.showEditor) {
            BudgetEditorSheet(vm: vm)
        }
        .refreshable { vm.reload() }
    }
}

struct BudgetRowView: View {
    let entry: BudgetEntry
    let onEdit: () -> Void

    var body: some View {
        Button(action: onEdit) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if let cat = entry.category {
                        Image(systemName: cat.icon)
                            .foregroundStyle(cat.color)
                    } else {
                        Image(systemName: "chart.pie.fill")
                            .foregroundStyle(.accentColor)
                    }
                    Text(entry.label)
                        .font(.subheadline).fontWeight(.medium)
                        .foregroundStyle(.primary)
                    Spacer()
                    if entry.limit > 0 {
                        Text(CurrencyFormatter.string(from: entry.spent))
                            .font(.subheadline)
                            .foregroundStyle(entry.isOverBudget ? .red : .primary)
                        Text("/ \(CurrencyFormatter.string(from: entry.limit))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(CurrencyFormatter.string(from: entry.spent))
                            .font(.subheadline)
                        Text("Sem limite")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if entry.limit > 0 {
                    ProgressView(value: entry.progress)
                        .tint(progressColor(entry))
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func progressColor(_ entry: BudgetEntry) -> Color {
        if entry.isOverBudget { return .red }
        if entry.progress > 0.8 { return .orange }
        return (entry.category?.color ?? .accentColor)
    }
}

struct BudgetEditorSheet: View {
    @ObservedObject var vm: BudgetViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("R$")
                            .font(.title2).fontWeight(.bold)
                            .foregroundStyle(.secondary)
                        TextField("0,00", value: $vm.editingLimit, format: .number)
                            .keyboardType(.decimalPad)
                            .font(.title2).fontWeight(.bold)
                            .focused($focused)
                    }
                } header: {
                    if let cat = vm.editingCategory {
                        Label("Orçamento para \(cat.rawValue)", systemImage: cat.icon)
                    } else {
                        Label("Orçamento total mensal", systemImage: "chart.pie.fill")
                    }
                }
            }
            .navigationTitle("Definir Orçamento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        vm.saveEditing()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { focused = true }
        }
    }
}
