import SwiftUI
import SwiftData
import Charts

struct BudgetsInsightsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MpesaTransaction.date, order: .reverse) private var transactions: [MpesaTransaction]
    @Query(sort: \CategoryBudget.categoryRaw) private var budgets: [CategoryBudget]

    @State private var editingBudget: CategoryBudget?
    @State private var budgetLimitText = ""

    private var thisMonthExpenses: [MpesaTransaction] {
        let calendar = Calendar.current
        let now = Date()
        return transactions.filter {
            $0.direction == .expense && calendar.isDate($0.date, equalTo: now, toGranularity: .month)
        }
    }

    private var spendByCategory: [ExpenseCategory: Double] {
        var map: [ExpenseCategory: Double] = [:]
        for tx in thisMonthExpenses {
            map[tx.category, default: 0] += tx.amount
        }
        return map
    }

    private var pieData: [(category: ExpenseCategory, amount: Double)] {
        spendByCategory
            .map { ($0.key, $0.value) }
            .sorted { $0.amount > $1.amount }
    }

    private var totalMonthlySpend: Double {
        thisMonthExpenses.reduce(0) { $0 + $1.amount }
    }

    private var feeBreakdownByType: [(type: MpesaTransactionType, fees: Double)] {
        let calendar = Calendar.current
        let now = Date()
        var map: [MpesaTransactionType: Double] = [:]
        for tx in transactions where tx.transactionCost > 0 && calendar.isDate(tx.date, equalTo: now, toGranularity: .month) {
            map[tx.type, default: 0] += tx.transactionCost
        }
        return map.map { ($0.key, $0.value) }.sorted { $0.fees > $1.fees }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    categoryDonutCard
                    mpesaFeesCard
                    monthlyBudgetsCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Budgets & Insights")
            .alert("Edit Monthly Budget", isPresented: Binding(
                get: { editingBudget != nil },
                set: { if !$0 { editingBudget = nil } }
            )) {
                TextField("Monthly limit (KES)", text: $budgetLimitText)
                    .keyboardType(.decimalPad)
                Button("Save") {
                    if let target = editingBudget, let amount = Double(budgetLimitText), amount >= 0 {
                        target.monthlyLimit = amount
                        target.updatedAt = Date()
                        try? modelContext.save()
                    }
                    editingBudget = nil
                }
                Button("Cancel", role: .cancel) {
                    editingBudget = nil
                }
            } message: {
                if let target = editingBudget {
                    Text("Set your monthly target for \(target.category.rawValue) in Kenyan Shillings.")
                }
            }
        }
    }

    private var categoryDonutCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("This Month's Spending Mix")
                .font(.headline)

            if pieData.isEmpty {
                Text("Import M-Pesa SMS transactions to see your category chart.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                ZStack {
                    Chart(pieData, id: \.category) { item in
                        SectorMark(
                            angle: .value("Spend", item.amount),
                            innerRadius: .ratio(0.62),
                            angularInset: 2
                        )
                        .foregroundStyle(item.category.color)
                        .cornerRadius(4)
                    }
                    .frame(height: 210)

                    VStack(spacing: 2) {
                        Text("Total Spent")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(KESFormatter.string(from: totalMonthlySpend, showDecimals: false))
                            .font(.headline.bold())
                            .monospacedDigit()
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(pieData.prefix(6), id: \.category) { item in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(item.category.color)
                                .frame(width: 9, height: 9)
                            Text(item.category.rawValue)
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Text(KESFormatter.string(from: item.amount, showDecimals: false))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var mpesaFeesCard: some View {
        let totalFees = feeBreakdownByType.reduce(0) { $0 + $1.fees }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Safaricom M-Pesa Charges", systemImage: "banknote")
                    .font(.headline)
                Spacer()
                Text(KESFormatter.string(from: totalFees))
                    .font(.headline.bold())
                    .foregroundStyle(.orange)
                    .monospacedDigit()
            }

            if feeBreakdownByType.isEmpty {
                Text("No M-Pesa transaction fees recorded this month.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(feeBreakdownByType, id: \.type) { item in
                    HStack {
                        Text(item.type.rawValue)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(KESFormatter.string(from: item.fees))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var monthlyBudgetsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Monthly Budgets")
                    .font(.headline)
                Spacer()
                Text("Tap to edit")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(budgets) { budget in
                let spent = spendByCategory[budget.category, default: 0]
                let ratio = budget.monthlyLimit > 0 ? spent / budget.monthlyLimit : 0
                let isOver = spent > budget.monthlyLimit && budget.monthlyLimit > 0

                Button {
                    editingBudget = budget
                    budgetLimitText = String(Int(budget.monthlyLimit))
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(budget.category.rawValue, systemImage: budget.category.iconName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(KESFormatter.string(from: spent, showDecimals: false)) / \(KESFormatter.string(from: budget.monthlyLimit, showDecimals: false))")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(isOver ? .red : .secondary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color(.tertiarySystemFill))
                                Capsule()
                                    .fill(isOver ? Color.red : budget.category.color)
                                    .frame(width: min(geo.size.width, max(6, geo.size.width * CGFloat(min(ratio, 1.0)))))
                            }
                        }
                        .frame(height: 8)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
