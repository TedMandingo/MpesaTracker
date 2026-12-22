import Foundation
import AppIntents
import SwiftData

/// App Intent exposed to Apple's iOS Shortcuts app so incoming Safaricom M-Pesa SMS messages
/// can be logged automatically in the background via a Personal Automation ("When I get a message from MPESA").
struct LogMpesaSMSIntent: AppIntent {
    static var title: LocalizedStringResource = "Log M-Pesa SMS"
    static var description = IntentDescription(
        "Parses a Safaricom M-Pesa confirmation SMS and saves the transaction to M-Pesa Pulse automatically."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "M-Pesa SMS Text",
        description: "The raw SMS body received from MPESA (pass 'Shortcut Input' from a Message automation)."
    )
    var messageText: String

    static var parameterSummary: some ParameterSummary {
        Summary("Log M-Pesa transaction from \(\.$messageText)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = SharedModelContainer.shared.mainContext
        let summary = MpesaImportService.importSMS(messageText, into: context)

        if summary.importedCount > 0, let tx = summary.latestTransaction {
            let formattedAmount = KESFormatter.signedString(from: tx.amount, direction: tx.direction)
            return .result(
                dialog: "Logged \(formattedAmount) (\(tx.counterparty)) under \(tx.category.rawValue)."
            )
        } else if summary.duplicateCount > 0 {
            return .result(dialog: "This M-Pesa SMS was already logged.")
        } else {
            return .result(dialog: "Could not recognize a Safaricom M-Pesa confirmation in that message.")
        }
    }
}

/// App Intent to quickly check the latest M-Pesa wallet balance and monthly spending via Siri or Shortcuts.
struct CheckMpesaSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Check M-Pesa Spending Summary"
    static var description = IntentDescription("Reports your latest M-Pesa balance and this month's total spend.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = SharedModelContainer.shared.mainContext
        let descriptor = FetchDescriptor<MpesaTransaction>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let transactions = (try? context.fetch(descriptor)) ?? []

        let latestBalance = transactions.first(where: { $0.balanceAfter != nil })?.balanceAfter
        let calendar = Calendar.current
        let now = Date()
        let monthSpend = transactions
            .filter { $0.direction == .expense && calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
            .reduce(0) { $0 + $1.totalOutflow }

        if let balance = latestBalance {
            return .result(
                dialog: "Your latest M-Pesa balance is \(KESFormatter.string(from: balance)). This month you've spent \(KESFormatter.string(from: monthSpend))."
            )
        } else {
            return .result(
                dialog: "This month you've spent \(KESFormatter.string(from: monthSpend)) across \(transactions.count) logged M-Pesa transactions."
            )
        }
    }
}

/// Registers built-in shortcuts so they appear immediately in the iOS Shortcuts app and Siri.
struct MpesaTrackerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogMpesaSMSIntent(),
            phrases: [
                "Log M-Pesa SMS in \(.applicationName)",
                "Track M-Pesa message with \(.applicationName)"
            ],
            shortTitle: "Log M-Pesa SMS",
            systemImageName: "message.badge.filled.fill"
        )
        AppShortcut(
            intent: CheckMpesaSummaryIntent(),
            phrases: [
                "Check M-Pesa spending in \(.applicationName)",
                "How much did I spend on M-Pesa in \(.applicationName)"
            ],
            shortTitle: "M-Pesa Summary",
            systemImageName: "chart.bar.doc.horizontal.fill"
        )
    }
}
