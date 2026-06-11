import SwiftUI

struct AddExpenseView: View {
    @StateObject private var vm = ExpenseViewModel()
    @Environment(\.dismiss) private var dismiss
    @FocusState private var amountFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("R$")
                            .font(.largeTitle).fontWeight(.bold)
                            .foregroundStyle(.secondary)
                        TextField("0,00", text: $vm.amount)
                            .keyboardType(.decimalPad)
                            .font(.largeTitle).fontWeight(.bold)
                            .focused($amountFocused)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Valor")
                }

                Section("Categoria") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ExpenseCategory.allCases) { cat in
                                CategoryChip(category: cat, isSelected: vm.category == cat) {
                                    vm.category = cat
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                }

                Section("Detalhes") {
                    TextField("Descrição (opcional)", text: $vm.descriptionText)
                    DatePicker("Data", selection: $vm.date, displayedComponents: .date)
                }

                if let err = vm.errorMessage {
                    Section {
                        Label(err, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Nova Despesa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        if vm.save() { dismiss() }
                    }
                    .fontWeight(.semibold)
                    .disabled(vm.amount.isEmpty)
                }
            }
            .onAppear { amountFocused = true }
        }
        .overlay(alignment: .bottom) {
            if vm.showSuccessToast {
                ToastView(message: "Despesa salva!")
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            vm.showSuccessToast = false
                        }
                    }
            }
        }
        .animation(.spring(response: 0.3), value: vm.showSuccessToast)
    }
}

struct CategoryChip: View {
    let category: ExpenseCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(isSelected ? category.color : category.color.opacity(0.12))
                        .frame(width: 40, height: 40)
                    Image(systemName: category.icon)
                        .font(.system(size: 16))
                        .foregroundStyle(isSelected ? .white : category.color)
                }
                Text(category.rawValue)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? category.color : .secondary)
                    .lineLimit(1)
            }
            .frame(width: 58)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.2), value: isSelected)
    }
}

struct ToastView: View {
    let message: String
    var body: some View {
        Text(message)
            .font(.subheadline).fontWeight(.medium)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.ultraThickMaterial, in: Capsule())
            .shadow(radius: 6, y: 2)
            .padding(.bottom, 40)
    }
}
