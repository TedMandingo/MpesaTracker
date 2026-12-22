import SwiftUI
import SwiftData

struct TransactionsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MpesaTransaction.date, order: .reverse) private var transactions: [MpesaTransaction]

    @State private var searchText = ""
    @State private var selectedDirection: TransactionDirection? = nil
    @State private var selectedCategory: ExpenseCategory? = nil
    @State private var activeTransaction: MpesaTransaction?

    let onOpenImport: () -> Void

    private var filtered: [MpesaTransaction] {
        transactions.filter { tx in
            if let dir = selectedDirection, tx.direction != dir { return false }
            if let cat = selectedCategory, tx.category != cat { return false }
            if !searchText.isEmpty {
                let q = searchText.lowercased()
                let matches = tx.counterparty.lowercased().contains(q)
                    || tx.referenceCode.lowercased().contains(q)
                    || (tx.accountNumber?.lowercased().contains(q) ?? false)
                    || tx.category.rawValue.lowercased().contains(q)
                    || tx.rawSMS.lowercased().contains(q)
                if !matches { return false }
            }
            return true
        }
    }

    private var groupedByDay: [(day: Date, items: [MpesaTransaction])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filtered) { tx in
            calendar.startOfDay(for: tx.date)
        }
        return grouped
            .map { (day: $0.key, items: $0.value) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterStrip
                List {
                    if filtered.isEmpty {
                        ContentUnavailableView(
                            "No Matching Transactions",
                            systemImage: "magnifyingglass",
                            description: Text("Try clearing filters or paste a new Safaricom M-Pesa SMS.")
                        )
                    } else {
                        ForEach(groupedByDay, id: \.day) { section in
                            Section {
                                ForEach(section.items) { tx in
                                    Button {
                                        activeTransaction = tx
                                    } label: {
                                        TransactionRowView(transaction: tx)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .onDelete { indexSet in
                                    for idx in indexSet {
                                        modelContext.delete(section.items[idx])
                                    }
                                    try? modelContext.save()
                                }
                            } header: {
                                Text(section.day, format: .dateTime.weekday(.wide).day().month(.abbreviated))
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("M-Pesa Activity")
            .searchable(text: $searchText, prompt: "Search merchant, code, or paybill")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenImport) {
                        Image(systemName: "plus.message.fill")
                    }
                }
            }
            .sheet(item: $activeTransaction) { tx in
                TransactionDetailView(transaction: tx)
            }
        }
    }

    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "All", isSelected: selectedDirection == nil && selectedCategory == nil) {
                    selectedDirection = nil
                    selectedCategory = nil
                }
                ForEach(TransactionDirection.allCases) { dir in
                    FilterChip(title: dir.label, isSelected: selectedDirection == dir) {
                        selectedDirection = (selectedDirection == dir) ? nil : dir
                    }
                }
                Menu {
                    Button("All Categories") { selectedCategory = nil }
                    ForEach(ExpenseCategory.allCases) { cat in
                        Button {
                            selectedCategory = cat
                        } label: {
                            Label(cat.rawValue, systemImage: cat.iconName)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(selectedCategory?.rawValue ?? "Category")
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        selectedCategory != nil ? Color(red: 0.08, green: 0.62, blue: 0.32) : Color(.secondarySystemFill),
                        in: Capsule()
                    )
                    .foregroundStyle(selectedCategory != nil ? .white : .primary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(.systemGroupedBackground))
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isSelected ? Color(red: 0.08, green: 0.62, blue: 0.32) : Color(.secondarySystemFill),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
    }
}

struct TransactionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var transaction: MpesaTransaction

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 6) {
                        Text(KESFormatter.signedString(from: transaction.amount, direction: transaction.direction))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(transaction.direction == .income ? Color(red: 0.08, green: 0.62, blue: 0.32) : .primary)
                        Text(transaction.counterparty)
                            .font(.headline)
                        Text("\(transaction.type.rawValue) • \(transaction.referenceCode)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section("Details") {
                    LabeledContent("Reference Code", value: transaction.referenceCode)
                    LabeledContent("Date & Time", value: transaction.date.formatted(date: .abbreviated, time: .shortened))
                    if let account = transaction.accountNumber, !account.isEmpty {
                        LabeledContent("Account / Phone", value: account)
                    }
                    LabeledContent("M-Pesa Fee", value: KESFormatter.string(from: transaction.transactionCost))
                    if let balance = transaction.balanceAfter {
                        LabeledContent("Balance After", value: KESFormatter.string(from: balance))
                    }
                }

                Section("Classification & Notes") {
                    Picker("Category", selection: Binding(
                        get: { transaction.category },
                        set: { transaction.category = $0 }
                    )) {
                        ForEach(ExpenseCategory.allCases) { cat in
                            Label(cat.rawValue, systemImage: cat.iconName).tag(cat)
                        }
                    }

                    TextField("Add personal note (e.g. Split dinner)", text: $transaction.notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                if !transaction.rawSMS.isEmpty {
                    Section("Original Safaricom SMS") {
                        Text(transaction.rawSMS)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("Receipt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
