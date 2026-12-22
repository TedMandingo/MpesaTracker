import SwiftUI
import SwiftData
import UIKit

struct SMSSyncView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query(sort: \MpesaTransaction.date, order: .reverse) private var transactions: [MpesaTransaction]

    @State private var pasteBuffer = ""
    @State private var lastResultMessage: String?
    @State private var showClearConfirmation = false

    private var previewParsedCount: Int {
        MpesaSMSParser.parseMultiple(pasteBuffer).count
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Automatic M-Pesa SMS Capture on iPhone", systemImage: "bolt.shield.fill")
                            .font(.headline)
                            .foregroundStyle(Color(red: 0.08, green: 0.62, blue: 0.32))

                        Text("iOS keeps Messages private from third-party apps. To auto-track every Safaricom M-Pesa SMS in real time, connect Apple Shortcuts once (takes 30 seconds):")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading, spacing: 8) {
                            SetupStepRow(number: "1", text: "Open Apple Shortcuts → tap Automation → + (New Automation).")
                            SetupStepRow(number: "2", text: "Choose Message → set Sender to \"MPESA\" (or Message Contains \"Confirmed.\").")
                            SetupStepRow(number: "3", text: "Select \"Run Immediately\" so it logs silently without asking.")
                            SetupStepRow(number: "4", text: "Add action \"Log M-Pesa SMS\" from M-Pesa Pulse and pass \"Shortcut Input\".")
                        }
                        .padding(.top, 2)

                        Button {
                            if let url = URL(string: "shortcuts://") {
                                openURL(url)
                            }
                        } label: {
                            Label("Open Apple Shortcuts App", systemImage: "arrow.up.forward.app.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.08, green: 0.62, blue: 0.32))
                        .padding(.top, 4)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Real-Time Auto-Sync")
                }

                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Paste one or multiple Safaricom SMS messages:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Paste Clipboard") {
                                if let text = UIPasteboard.general.string {
                                    pasteBuffer = text
                                }
                            }
                            .font(.caption.weight(.semibold))
                        }

                        TextEditor(text: $pasteBuffer)
                            .font(.caption.monospaced())
                            .frame(minHeight: 120)
                            .padding(6)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))

                        HStack {
                            if previewParsedCount > 0 {
                                Label("\(previewParsedCount) M-Pesa SMS detected", systemImage: "checkmark.circle.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color(red: 0.08, green: 0.62, blue: 0.32))
                            } else if !pasteBuffer.isEmpty {
                                Label("No valid M-Pesa confirmation detected yet", systemImage: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                            Spacer()
                            Button("Import") {
                                let summary = MpesaImportService.importSMS(pasteBuffer, into: modelContext)
                                if summary.importedCount > 0 {
                                    lastResultMessage = "Imported \(summary.importedCount) new transaction(s)" + (summary.duplicateCount > 0 ? " (\(summary.duplicateCount) duplicate skipped)." : ".")
                                    pasteBuffer = ""
                                } else if summary.duplicateCount > 0 {
                                    lastResultMessage = "All \(summary.duplicateCount) message(s) were already imported."
                                } else {
                                    lastResultMessage = "Could not find a valid Safaricom M-Pesa confirmation SMS."
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.08, green: 0.62, blue: 0.32))
                            .disabled(previewParsedCount == 0)
                        }

                        if let status = lastResultMessage {
                            Text(status)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Manual / Bulk SMS Import")
                }

                Section("Data & Tools") {
                    if !transactions.isEmpty {
                        ShareLink(
                            item: MpesaImportService.exportCSV(transactions: transactions),
                            preview: SharePreview("M-Pesa Transactions CSV")
                        ) {
                            Label("Export \(transactions.count) Transactions to CSV", systemImage: "square.and.arrow.up")
                        }
                    }

                    Button {
                        let summary = MpesaImportService.importSMS(SampleMpesaData.bulkSampleText, into: modelContext)
                        lastResultMessage = "Loaded \(summary.importedCount) sample Safaricom SMS messages."
                    } label: {
                        Label("Load Sample Safaricom SMS Data", systemImage: "sparkles")
                    }

                    if !transactions.isEmpty {
                        Button(role: .destructive) {
                            showClearConfirmation = true
                        } label: {
                            Label("Clear All Transactions", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle("SMS Sync")
            .confirmationDialog("Delete all logged M-Pesa transactions?", isPresented: $showClearConfirmation, titleVisibility: .visible) {
                Button("Delete All", role: .destructive) {
                    for tx in transactions {
                        modelContext.delete(tx)
                    }
                    try? modelContext.save()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

private struct SetupStepRow: View {
    let number: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color(red: 0.08, green: 0.62, blue: 0.32), in: Circle())
            Text(text)
                .font(.caption)
                .foregroundStyle(.primary)
        }
    }
}

struct QuickPasteSMSSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var smsInput = ""
    @State private var feedback: String?

    private var parsedPreview: [ParsedMpesaTransaction] {
        MpesaSMSParser.parseMultiple(smsInput)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack {
                    Text("Paste Safaricom M-Pesa SMS")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Button {
                        if let clip = UIPasteboard.general.string {
                            smsInput = clip
                        }
                    } label: {
                        Label("Paste", systemImage: "doc.on.clipboard")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }

                TextEditor(text: $smsInput)
                    .font(.callout.monospaced())
                    .padding(10)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                    .frame(minHeight: 150)

                if !parsedPreview.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Detected \(parsedPreview.count) transaction(s):")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(red: 0.08, green: 0.62, blue: 0.32))
                        ForEach(parsedPreview.prefix(4)) { tx in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tx.counterparty)
                                        .font(.caption.weight(.semibold))
                                    Text("\(tx.type.rawValue) • \(tx.category.rawValue)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(KESFormatter.signedString(from: tx.amount, direction: tx.direction))
                                    .font(.caption.bold())
                                    .monospacedDigit()
                            }
                            .padding(10)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                } else if let feedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Spacer()
            }
            .padding(16)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Import M-Pesa SMS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let summary = MpesaImportService.importSMS(smsInput, into: modelContext)
                        if summary.importedCount > 0 {
                            dismiss()
                        } else if summary.duplicateCount > 0 {
                            feedback = "Already imported (\(summary.duplicateCount) duplicate)."
                        } else {
                            feedback = "No valid Safaricom M-Pesa confirmation SMS found."
                        }
                    }
                    .disabled(parsedPreview.isEmpty)
                }
            }
        }
    }
}
