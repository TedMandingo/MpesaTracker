import Foundation
import SwiftData

/// Shared SwiftData container and deduplicated SMS import pipeline used by both the SwiftUI UI and AppIntents.
enum SharedModelContainer {
    static let schema = Schema([
        MpesaTransaction.self,
        CategoryBudget.self
    ])

    @MainActor
    static let shared: ModelContainer = {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to initialize MpesaTracker SwiftData container: \(error)")
        }
    }()

    @MainActor
    static func inMemory() throws -> ModelContainer {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
}

struct ImportSummary: Equatable {
    let importedCount: Int
    let duplicateCount: Int
    let failedCount: Int
    let latestTransaction: ParsedMpesaTransaction?
}

enum MpesaImportService {
    /// Parses one or more Safaricom M-Pesa SMS messages and inserts non-duplicate records into SwiftData.
    @MainActor
    @discardableResult
    static func importSMS(_ rawText: String, into context: ModelContext) -> ImportSummary {
        let parsed = MpesaSMSParser.parseMultiple(rawText)
        guard !parsed.isEmpty else {
            return ImportSummary(importedCount: 0, duplicateCount: 0, failedCount: 1, latestTransaction: nil)
        }

        let existingDescriptor = FetchDescriptor<MpesaTransaction>()
        let existingCodes = Set((try? context.fetch(existingDescriptor))?.map(\.referenceCode) ?? [])

        var imported = 0
        var duplicates = 0
        var latest: ParsedMpesaTransaction?

        for item in parsed {
            if existingCodes.contains(item.referenceCode) {
                duplicates += 1
                continue
            }

            let record = MpesaTransaction(
                referenceCode: item.referenceCode,
                amount: item.amount,
                transactionCost: item.transactionCost,
                balanceAfter: item.balanceAfter,
                counterparty: item.counterparty,
                accountNumber: item.accountNumber,
                date: item.date,
                type: item.type,
                direction: item.direction,
                category: item.category,
                rawSMS: item.rawSMS
            )
            context.insert(record)
            imported += 1
            latest = item
        }

        try? context.save()
        return ImportSummary(
            importedCount: imported,
            duplicateCount: duplicates,
            failedCount: 0,
            latestTransaction: latest ?? parsed.last
        )
    }

    /// Seeds default monthly budgets if the user has not configured any yet.
    @MainActor
    static func seedDefaultBudgetsIfNeeded(in context: ModelContext) {
        let descriptor = FetchDescriptor<CategoryBudget>()
        let count = (try? context.fetchCount(descriptor)) ?? 0
        guard count == 0 else { return }

        let defaults: [(ExpenseCategory, Double)] = [
            (.groceries, 15_000),
            (.utilities, 12_000),
            (.transport, 10_000),
            (.dining, 8_000),
            (.airtime, 3_000),
            (.transfers, 15_000),
            (.shopping, 10_000)
        ]

        for (category, limit) in defaults {
            context.insert(CategoryBudget(category: category, monthlyLimit: limit))
        }
        try? context.save()
    }

    /// Exports all transactions to CSV text for spreadsheet analysis or backup.
    static func exportCSV(transactions: [MpesaTransaction]) -> String {
        let formatter = ISO8601DateFormatter()
        var lines = [
            "Reference,Date,Type,Direction,Category,Counterparty,Account,Amount (KES),Fee (KES),Balance After (KES),Notes"
        ]
        for tx in transactions.sorted(by: { $0.date > $1.date }) {
            let escapedCounterparty = tx.counterparty.replacingOccurrences(of: "\"", with: "\"\"")
            let escapedAccount = (tx.accountNumber ?? "").replacingOccurrences(of: "\"", with: "\"\"")
            let escapedNotes = tx.notes.replacingOccurrences(of: "\"", with: "\"\"")
            let balance = tx.balanceAfter.map { String(format: "%.2f", $0) } ?? ""
            lines.append(
                "\(tx.referenceCode),\(formatter.string(from: tx.date)),\"\(tx.type.rawValue)\",\(tx.direction.rawValue),\"\(tx.category.rawValue)\",\"\(escapedCounterparty)\",\"\(escapedAccount)\",\(String(format: "%.2f", tx.amount)),\(String(format: "%.2f", tx.transactionCost)),\(balance),\"\(escapedNotes)\""
            )
        }
        return lines.joined(separator: "\n")
    }
}
