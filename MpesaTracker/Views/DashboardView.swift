import SwiftUI
import SwiftData
import Charts

enum DashboardPeriod: String, CaseIterable, Identifiable {
    case thisMonth = "This Month"
    case last30Days = "30 Days"
    case allTime = "All Time"

    var id: String { rawValue }
}

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MpesaTransaction.date, order: .reverse) private var allTransactions: [MpesaTransaction]

    @State private var period: DashboardPeriod = .thisMonth
    @State private var selectedTransaction: MpesaTransaction?

    let onOpenImport: () -> Void
    let onOpenSyncTab: () -> Void
    let onOpenTransactionsTab: () -> Void

    private var filteredTransactions: [MpesaTransaction] {
        let calendar = Calendar.current
        let now = Date()
        switch period {
        case .thisMonth:
            return allTransactions.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
        case .last30Days:
            let cutoff = calendar.date(byAdding: .day, value: -30, to: now) ?? now
            return allTransactions.filter { $0.date >= cutoff }
        case .allTime:
            return allTransactions
        }
    }

    private var latestBalance: Double? {
        allTransactions.first(where: { $0.balanceAfter != nil })?.balanceAfter
    }

    private var totalIncome: Double {
        filteredTransactions.filter { $0.direction == .income }.reduce(0) { $0 + $1.amount }
    }

    private var totalExpense: Double {
        filteredTransactions.filter { $0.direction == .expense }.reduce(0) { $0 + $1.amount }
    }

    private var totalFees: Double {
        filteredTransactions.reduce(0) { $0 + $1.transactionCost }
    }

    private var totalSaved: Double {
        filteredTransactions.filter { $0.type == .savingsDeposit }.reduce(0) { $0 + $1.amount }
    }

    private var categoryBreakdown: [(category: ExpenseCategory, total: Double)] {
        var totals: [ExpenseCategory: Double] = [:]
        for tx in filteredTransactions where tx.direction == .expense {
            totals[tx.category, default: 0] += tx.amount
        }
        return totals
            .map { ($0.key, $0.value) }
            .sorted { $0.total > $1.total }
    }

    private struct DailyFlowPoint: Identifiable {
        let id = UUID()
        let day: Date
        let kind: String
        let amount: Double
    }

    private var dailyFlowData: [DailyFlowPoint] {
        let calendar = Calendar.current
        var incomeByDay: [Date: Double] = [:]
        var expenseByDay: [Date: Double] = [:]

        for tx in filteredTransactions {
            let startOfDay = calendar.startOfDay(for: tx.date)
            if tx.direction == .income {
                incomeByDay[startOfDay, default: 0] += tx.amount
            } else if tx.direction == .expense {
                expenseByDay[startOfDay, default: 0] += tx.amount
            }
        }

        let uniqueDays = Set(incomeByDay.keys).union(expenseByDay.keys).sorted().suffix(10)
        var points: [DailyFlowPoint] = []
        for day in uniqueDays {
            if let inc = incomeByDay[day], inc > 0 {
                points.append(DailyFlowPoint(day: day, kind: "In", amount: inc))
            }
            if let exp = expenseByDay[day], exp > 0 {
                points.append(DailyFlowPoint(day: day, kind: "Out", amount: exp))
            }
        }
        return points
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if allTransactions.isEmpty {
                        emptyOnboardingCard
                    } else {
                        balanceHeroCard
                        periodPicker
                        quickMetricsGrid
                        cashFlowChartCard
                        topCategoriesCard
                        recentActivityCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("M-Pesa Pulse")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenImport) {
                        Label("Import SMS", systemImage: "plus.message.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .sheet(item: $selectedTransaction) { tx in
                TransactionDetailView(transaction: tx)
            }
        }
    }

    // MARK: - Subviews

    private var emptyOnboardingCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Color(red: 0.08, green: 0.62, blue: 0.32).opacity(0.14))
                    .frame(width: 76, height: 76)
                Image(systemName: "waveform.path.ecg.rectangle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Color(red: 0.08, green: 0.62, blue: 0.32))
            }

            VStack(spacing: 6) {
                Text("Track Your Safaricom M-Pesa")
                    .font(.title3.bold())
                Text("Automatically log incoming M-Pesa SMS messages via iOS Shortcuts or paste your messages to build your live dashboard.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                Button(action: onOpenSyncTab) {
                    Label("Set Up Auto-SMS Shortcut", systemImage: "bolt.horizontal.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.08, green: 0.62, blue: 0.32))

                Button(action: onOpenImport) {
                    Label("Paste M-Pesa SMS Messages", systemImage: "doc.on.clipboard.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                }
                .buttonStyle(.bordered)

                Button {
                    MpesaImportService.importSMS(SampleMpesaData.bulkSampleText, into: modelContext)
                } label: {
                    Text("Load Realistic Sample M-Pesa Data")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.top, 20)
    }

    private var balanceHeroCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("M-PESA WALLET BALANCE")
                        .font(.caption.weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.82))
                    Text(latestBalance.map { KESFormatter.string(from: $0) } ?? "Ksh —")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                Spacer()
                Button(action: onOpenSyncTab) {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.fill")
                            .font(.caption2)
                        Text("Auto-SMS")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.20), in: Capsule())
                    .foregroundStyle(.white)
                }
            }

            Divider()
                .overlay(.white.opacity(0.22))

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Money In", systemImage: "arrow.down.left")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                    Text(KESFormatter.string(from: totalIncome, showDecimals: false))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Label("Money Out", systemImage: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                    Text(KESFormatter.string(from: totalExpense, showDecimals: false))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Label("M-Pesa Fees", systemImage: "percent")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                    Text(KESFormatter.string(from: totalFees, showDecimals: false))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.56, blue: 0.28),
                    Color(red: 0.03, green: 0.38, blue: 0.21)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: Color(red: 0.05, green: 0.45, blue: 0.22).opacity(0.25), radius: 14, y: 6)
    }

    private var periodPicker: some View {
        Picker("Period", selection: $period) {
            ForEach(DashboardPeriod.allCases) { p in
                Text(p.rawValue).tag(p)
            }
        }
        .pickerStyle(.segmented)
    }

    private var quickMetricsGrid: some View {
        let netFlow = totalIncome - totalExpense - totalFees
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            MetricTile(
                title: "Net Cash Flow",
                value: KESFormatter.string(from: netFlow, showDecimals: false),
                subtitle: netFlow >= 0 ? "Positive surplus" : "Spending exceeded income",
                icon: netFlow >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill",
                tint: netFlow >= 0 ? Color(red: 0.08, green: 0.62, blue: 0.32) : .red
            )
            MetricTile(
                title: "Saved (M-Shwari)",
                value: KESFormatter.string(from: totalSaved, showDecimals: false),
                subtitle: "\(filteredTransactions.count) SMS logged",
                icon: "leaf.circle.fill",
                tint: Color(red: 0.08, green: 0.58, blue: 0.52)
            )
        }
    }

    private var cashFlowChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Cash Flow Activity")
                    .font(.headline)
                Spacer()
                Text(period.rawValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if dailyFlowData.isEmpty {
                Text("No cash flow data in this period.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 140)
            } else {
                Chart(dailyFlowData) { point in
                    BarMark(
                        x: .value("Day", point.day, unit: .day),
                        y: .value("Amount", point.amount)
                    )
                    .foregroundStyle(by: .value("Type", point.kind))
                    .position(by: .value("Type", point.kind))
                    .cornerRadius(4)
                }
                .chartForegroundStyleScale([
                    "In": Color(red: 0.10, green: 0.66, blue: 0.35),
                    "Out": Color(red: 0.92, green: 0.35, blue: 0.28)
                ])
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let num = value.as(Double.self) {
                                Text(num >= 1000 ? "\(Int(num / 1000))k" : "\(Int(num))")
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 180)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var topCategoriesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top Spending Categories")
                .font(.headline)

            if categoryBreakdown.isEmpty {
                Text("No expenses recorded in this period.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                let maxTotal = categoryBreakdown.first?.total ?? 1
                VStack(spacing: 12) {
                    ForEach(categoryBreakdown.prefix(5), id: \.category) { entry in
                        VStack(spacing: 6) {
                            HStack {
                                Label(entry.category.rawValue, systemImage: entry.category.iconName)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(KESFormatter.string(from: entry.total, showDecimals: false))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color(.tertiarySystemFill))
                                    Capsule()
                                        .fill(entry.category.color)
                                        .frame(width: max(8, geo.size.width * CGFloat(entry.total / maxTotal)))
                                }
                            }
                            .frame(height: 7)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var recentActivityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent M-Pesa Transactions")
                    .font(.headline)
                Spacer()
                Button("See All", action: onOpenTransactionsTab)
                    .font(.subheadline.weight(.semibold))
            }

            VStack(spacing: 0) {
                ForEach(Array(filteredTransactions.prefix(6).enumerated()), id: \.element.referenceCode) { index, tx in
                    Button {
                        selectedTransaction = tx
                    } label: {
                        TransactionRowView(transaction: tx)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)

                    if index < min(5, filteredTransactions.count - 1) {
                        Divider().padding(.leading, 52)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: icon)
                    .foregroundStyle(tint)
            }
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct TransactionRowView: View {
    let transaction: MpesaTransaction

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(transaction.category.color.opacity(0.15))
                    .frame(width: 42, height: 42)
                Image(systemName: transaction.category.iconName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(transaction.category.color)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.counterparty)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(transaction.type.rawValue)
                    Text("•")
                    Text(transaction.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(KESFormatter.signedString(from: transaction.amount, direction: transaction.direction))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(amountColor)
                if transaction.transactionCost > 0 {
                    Text("Fee \(KESFormatter.string(from: transaction.transactionCost, showDecimals: false))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var amountColor: Color {
        switch transaction.direction {
        case .income: return Color(red: 0.08, green: 0.62, blue: 0.32)
        case .expense: return .primary
        case .transfer: return .blue
        }
    }
}
