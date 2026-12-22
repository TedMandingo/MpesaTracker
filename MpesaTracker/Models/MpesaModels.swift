import Foundation
import SwiftData
import SwiftUI

/// Direction of cash flow for dashboard totals and charts.
enum TransactionDirection: String, Codable, CaseIterable, Identifiable {
    case income
    case expense
    case transfer

    var id: String { rawValue }

    var label: String {
        switch self {
        case .income: return "Money In"
        case .expense: return "Money Out"
        case .transfer: return "Savings / Transfer"
        }
    }

    var sign: String {
        switch self {
        case .income: return "+"
        case .expense: return "-"
        case .transfer: return ""
        }
    }
}

/// Safaricom M-Pesa transaction classification derived from SMS wording.
enum MpesaTransactionType: String, Codable, CaseIterable, Identifiable {
    case receive = "Received"
    case sendMoney = "Send Money"
    case paybill = "Paybill"
    case buyGoods = "Buy Goods (Till)"
    case withdraw = "Agent / ATM Withdraw"
    case deposit = "Agent Deposit"
    case airtime = "Airtime & Bundles"
    case fulizaLoan = "Fuliza Overdraft"
    case fulizaRepayment = "Fuliza Repayment"
    case savingsDeposit = "M-Shwari / Savings In"
    case savingsWithdraw = "M-Shwari / Savings Out"
    case reversal = "Reversal"
    case other = "Other"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .receive: return "arrow.down.left.circle.fill"
        case .sendMoney: return "paperplane.circle.fill"
        case .paybill: return "building.columns.circle.fill"
        case .buyGoods: return "bag.circle.fill"
        case .withdraw: return "banknote.fill"
        case .deposit: return "plus.circle.fill"
        case .airtime: return "antenna.radiowaves.left.and.right.circle.fill"
        case .fulizaLoan: return "bolt.circle.fill"
        case .fulizaRepayment: return "checkmark.shield.fill"
        case .savingsDeposit, .savingsWithdraw: return "leaf.circle.fill"
        case .reversal: return "arrow.uturn.backward.circle.fill"
        case .other: return "doc.text.fill"
        }
    }
}

/// High-level personal finance spending/income categories tailored for Kenya.
enum ExpenseCategory: String, Codable, CaseIterable, Identifiable {
    case groceries = "Groceries"
    case utilities = "Bills & Utilities"
    case transport = "Transport & Fuel"
    case dining = "Food & Dining"
    case airtime = "Airtime & Data"
    case rent = "Rent & Housing"
    case transfers = "People & Transfers"
    case health = "Health & Pharmacy"
    case shopping = "Shopping"
    case savings = "Savings & MMF"
    case fuliza = "Fuliza & Loans"
    case cash = "Cash Withdrawal"
    case income = "Income & Deposits"
    case uncategorized = "Uncategorized"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .groceries: return "cart.fill"
        case .utilities: return "bolt.fill"
        case .transport: return "car.fill"
        case .dining: return "fork.knife"
        case .airtime: return "wifi"
        case .rent: return "house.fill"
        case .transfers: return "person.2.fill"
        case .health: return "cross.case.fill"
        case .shopping: return "bag.fill"
        case .savings: return "chart.line.uptrend.xyaxis"
        case .fuliza: return "creditcard.fill"
        case .cash: return "banknote.fill"
        case .income: return "arrow.down.circle.fill"
        case .uncategorized: return "tag.fill"
        }
    }

    var color: Color {
        switch self {
        case .groceries: return Color(red: 0.16, green: 0.68, blue: 0.38)
        case .utilities: return Color(red: 0.95, green: 0.61, blue: 0.07)
        case .transport: return Color(red: 0.20, green: 0.52, blue: 0.92)
        case .dining: return Color(red: 0.91, green: 0.34, blue: 0.29)
        case .airtime: return Color(red: 0.08, green: 0.72, blue: 0.65)
        case .rent: return Color(red: 0.55, green: 0.36, blue: 0.88)
        case .transfers: return Color(red: 0.36, green: 0.45, blue: 0.94)
        case .health: return Color(red: 0.90, green: 0.26, blue: 0.53)
        case .shopping: return Color(red: 0.96, green: 0.47, blue: 0.20)
        case .savings: return Color(red: 0.11, green: 0.62, blue: 0.46)
        case .fuliza: return Color(red: 0.82, green: 0.20, blue: 0.24)
        case .cash: return Color(red: 0.48, green: 0.53, blue: 0.58)
        case .income: return Color(red: 0.13, green: 0.67, blue: 0.35)
        case .uncategorized: return Color(red: 0.56, green: 0.56, blue: 0.58)
        }
    }

    static var budgetableCategories: [ExpenseCategory] {
        allCases.filter { $0 != .income && $0 != .uncategorized }
    }
}

/// Persisted M-Pesa transaction stored in SwiftData.
@Model
final class MpesaTransaction {
    @Attribute(.unique) var referenceCode: String
    var amount: Double
    var transactionCost: Double
    var balanceAfter: Double?
    var counterparty: String
    var accountNumber: String?
    var date: Date
    var typeRaw: String
    var directionRaw: String
    var categoryRaw: String
    var notes: String
    var rawSMS: String
    var importedAt: Date

    init(
        referenceCode: String,
        amount: Double,
        transactionCost: Double = 0,
        balanceAfter: Double? = nil,
        counterparty: String,
        accountNumber: String? = nil,
        date: Date,
        type: MpesaTransactionType,
        direction: TransactionDirection,
        category: ExpenseCategory,
        notes: String = "",
        rawSMS: String = ""
    ) {
        self.referenceCode = referenceCode.uppercased()
        self.amount = amount
        self.transactionCost = transactionCost
        self.balanceAfter = balanceAfter
        self.counterparty = counterparty
        self.accountNumber = accountNumber
        self.date = date
        self.typeRaw = type.rawValue
        self.directionRaw = direction.rawValue
        self.categoryRaw = category.rawValue
        self.notes = notes
        self.rawSMS = rawSMS
        self.importedAt = Date()
    }

    var type: MpesaTransactionType {
        get { MpesaTransactionType(rawValue: typeRaw) ?? .other }
        set { typeRaw = newValue.rawValue }
    }

    var direction: TransactionDirection {
        get { TransactionDirection(rawValue: directionRaw) ?? .expense }
        set { directionRaw = newValue.rawValue }
    }

    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .uncategorized }
        set { categoryRaw = newValue.rawValue }
    }

    /// Total outflow including Safaricom transaction fee for expenses.
    var totalOutflow: Double {
        direction == .expense ? amount + transactionCost : 0
    }
}

/// Monthly budget target per spending category.
@Model
final class CategoryBudget {
    @Attribute(.unique) var categoryRaw: String
    var monthlyLimit: Double
    var updatedAt: Date

    init(category: ExpenseCategory, monthlyLimit: Double) {
        self.categoryRaw = category.rawValue
        self.monthlyLimit = monthlyLimit
        self.updatedAt = Date()
    }

    var category: ExpenseCategory {
        ExpenseCategory(rawValue: categoryRaw) ?? .uncategorized
    }
}

/// Currency formatting utilities for Kenyan Shillings (KES / Ksh).
enum KESFormatter {
    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.groupingSeparator = ","
        return formatter
    }()

    private static let compactFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        formatter.groupingSeparator = ","
        return formatter
    }()

    static func string(from amount: Double, showDecimals: Bool = true) -> String {
        let formatter = showDecimals ? numberFormatter : compactFormatter
        let formatted = formatter.string(from: NSNumber(value: abs(amount))) ?? String(format: "%.2f", abs(amount))
        let prefix = amount < 0 ? "-Ksh " : "Ksh "
        return "\(prefix)\(formatted)"
    }

    static func signedString(from amount: Double, direction: TransactionDirection) -> String {
        let formatted = numberFormatter.string(from: NSNumber(value: abs(amount))) ?? String(format: "%.2f", abs(amount))
        return "\(direction.sign)Ksh \(formatted)"
    }
}
