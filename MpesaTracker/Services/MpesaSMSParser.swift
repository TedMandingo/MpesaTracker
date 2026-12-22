import Foundation

/// Parsed value-type representation of a Safaricom M-Pesa confirmation SMS.
struct ParsedMpesaTransaction: Equatable, Identifiable {
    var id: String { referenceCode }
    let referenceCode: String
    let amount: Double
    let transactionCost: Double
    let balanceAfter: Double?
    let counterparty: String
    let accountNumber: String?
    let date: Date
    let type: MpesaTransactionType
    let direction: TransactionDirection
    let category: ExpenseCategory
    let rawSMS: String
}

/// Parses real Safaricom Kenya M-Pesa confirmation SMS messages (single or bulk pasted).
struct MpesaSMSParser {
    private static let nairobiTimeZone = TimeZone(identifier: "Africa/Nairobi") ?? .current

    /// Splits a multi-message paste into individual Safaricom SMS blocks and parses each one.
    static func parseMultiple(_ input: String) -> [ParsedMpesaTransaction] {
        let normalized = input
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalized.isEmpty else { return [] }

        // Split right before every M-Pesa reference code prefix like "UB45XY7890 Confirmed."
        let pattern = #"(?=[A-Z0-9]{8,12}\s+Confirmed\.?)"#
        let chunks: [String]
        if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
            let ns = normalized as NSString
            let matches = regex.matches(in: normalized, range: NSRange(location: 0, length: ns.length))
            if matches.count > 1 {
                var splitParts: [String] = []
                for idx in matches.indices {
                    let start = matches[idx].range.location
                    let end = (idx + 1 < matches.count) ? matches[idx + 1].range.location : ns.length
                    let part = ns.substring(with: NSRange(location: start, length: end - start))
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !part.isEmpty {
                        splitParts.append(part)
                    }
                }
                chunks = splitParts
            } else {
                chunks = [normalized]
            }
        } else {
            chunks = [normalized]
        }

        var results: [ParsedMpesaTransaction] = []
        var seenCodes: Set<String> = []

        for chunk in chunks {
            if let parsed = parseSingle(chunk), !seenCodes.contains(parsed.referenceCode) {
                seenCodes.insert(parsed.referenceCode)
                results.append(parsed)
            }
        }
        return results
    }

    /// Parses a single Safaricom M-Pesa SMS message. Returns `nil` if the text is not a valid M-Pesa confirmation.
    static func parseSingle(_ rawInput: String) -> ParsedMpesaTransaction? {
        let cleaned = rawInput
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Extract reference code (e.g. SLK8A9B2C1 Confirmed.)
        guard let refCode = firstMatch(in: cleaned, pattern: #"^([A-Z0-9]{8,12})\s+Confirmed\.?"#)?.uppercased() else {
            return nil
        }

        // 2. Extract common metadata: balance, transaction cost, timestamp
        let balance = extractBalance(from: cleaned)
        let cost = extractTransactionCost(from: cleaned)
        let date = extractDate(from: cleaned) ?? Date()

        // 3. Match specific Safaricom M-Pesa templates in priority order

        // 3a. Reversal
        if let amountStr = firstMatch(in: cleaned, pattern: #"Reversal of transaction\s+[A-Z0-9]+\b.*?Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+is credited"#),
           let amount = parseMoney(amountStr) {
            let reversedRef = firstMatch(in: cleaned, pattern: #"Reversal of transaction\s+([A-Z0-9]+)"#)
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: 0,
                balance: balance,
                counterparty: reversedRef.map { "Reversal (\($0))" } ?? "M-PESA Reversal",
                accountNumber: reversedRef,
                date: date,
                type: .reversal,
                direction: .income,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3b. Receive Money
        if let captures = allGroups(in: cleaned, pattern: #"You have received\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+from\s+(.+?)\s+on\s+\d{1,2}/\d{1,2}/\d{2,4}"#),
           captures.count >= 2,
           let amount = parseMoney(captures[0]) {
            let (name, phone) = splitCounterpartyAndPhone(captures[1])
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: 0,
                balance: balance,
                counterparty: name,
                accountNumber: phone,
                date: date,
                type: .receive,
                direction: .income,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3c. Cash Deposit at Agent ("Give Ksh5,000.00 cash to ...")
        if let captures = allGroups(in: cleaned, pattern: #"Give\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+cash to\s+(.+?)(?:\s+New M-PESA|\s+M-PESA balance|\.|$)"#),
           captures.count >= 2,
           let amount = parseMoney(captures[0]) {
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: cleanCounterparty(captures[1]),
                accountNumber: nil,
                date: date,
                type: .deposit,
                direction: .income,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3d. Cash Withdrawal ("Withdraw Ksh2,000.00 from 123456 - AGENT NAME")
        if let captures = allGroups(in: cleaned, pattern: #"Withdraw\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+from\s+(.+?)(?:\s+New M-PESA|\s+M-PESA balance|\.|$)"#),
           captures.count >= 2,
           let amount = parseMoney(captures[0]) {
            let rawAgent = cleanCounterparty(captures[1])
            let (agentName, agentCode) = splitAgentCode(rawAgent)
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: agentName,
                accountNumber: agentCode,
                date: date,
                type: .withdraw,
                direction: .expense,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3e. Airtime Purchase ("You bought Ksh100.00 of airtime [for 07...] on ...")
        if let captures = allGroups(in: cleaned, pattern: #"You bought\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+of airtime(?:\s+for\s+([+\d]+))?"#),
           !captures.isEmpty,
           let amount = parseMoney(captures[0]) {
            let recipient = captures.count > 1 && !captures[1].isEmpty ? captures[1] : nil
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: recipient.map { "Safaricom Airtime (\($0))" } ?? "Safaricom Airtime",
                accountNumber: recipient,
                date: date,
                type: .airtime,
                direction: .expense,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3f. Fuliza Overdraft Repayment
        if let amountStr = firstMatch(in: cleaned, pattern: #"Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+from your M-PESA has been used to (?:fully|partially) pay your outstanding Fuliza"#),
           let amount = parseMoney(amountStr) {
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: "Fuliza M-PESA Repayment",
                accountNumber: nil,
                date: date,
                type: .fulizaRepayment,
                direction: .expense,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3g. Fuliza Overdraft Drawn
        if let amountStr = firstMatch(in: cleaned, pattern: #"Fuliza M-PESA amount is\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)"#),
           let amount = parseMoney(amountStr) {
            let accessFee = firstMatch(in: cleaned, pattern: #"Access Fee charged\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)"#).flatMap(parseMoney) ?? 0
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: accessFee,
                balance: balance,
                counterparty: "Fuliza M-PESA Overdraft",
                accountNumber: nil,
                date: date,
                type: .fulizaLoan,
                direction: .transfer,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3h. M-Shwari / KCB M-PESA Savings Transfers
        if let captures = allGroups(in: cleaned, pattern: #"Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+transferred\s+(to|from)\s+(.+?)\s+on\s+\d{1,2}/\d{1,2}/\d{2,4}"#),
           captures.count >= 3,
           let amount = parseMoney(captures[0]) {
            let isToSavings = captures[1].lowercased() == "to"
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: cleanCounterparty(captures[2]),
                accountNumber: nil,
                date: date,
                type: isToSavings ? .savingsDeposit : .savingsWithdraw,
                direction: isToSavings ? .transfer : .income,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3i. Paybill ("Ksh3,450.00 sent/paid to KPLC PREPAID for account 142536 on ...")
        if let captures = allGroups(in: cleaned, pattern: #"Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+(?:sent|paid)\s+to\s+(.+?)\s+for account\s+(.+?)\s+on\s+\d{1,2}/\d{1,2}/\d{2,4}"#),
           captures.count >= 3,
           let amount = parseMoney(captures[0]) {
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: cleanCounterparty(captures[1]),
                accountNumber: captures[2].trimmingCharacters(in: .whitespacesAndNewlines),
                date: date,
                type: .paybill,
                direction: .expense,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3j. Buy Goods / Till ("Ksh850.00 paid to NAIVAS SUPERMARKET. on ...")
        if let captures = allGroups(in: cleaned, pattern: #"Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+paid to\s+(.+?)\.?\s+on\s+\d{1,2}/\d{1,2}/\d{2,4}"#),
           captures.count >= 2,
           let amount = parseMoney(captures[0]) {
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: cleanCounterparty(captures[1]),
                accountNumber: nil,
                date: date,
                type: .buyGoods,
                direction: .expense,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        // 3k. Send Money / Pochi la Biashara ("Ksh1,500.00 sent to JOHN KAMAU 0712345678 on ...")
        if let captures = allGroups(in: cleaned, pattern: #"Ksh\s*([\d,]+(?:\.\d{1,2})?)\s+sent to\s+(.+?)\s+on\s+\d{1,2}/\d{1,2}/\d{2,4}"#),
           captures.count >= 2,
           let amount = parseMoney(captures[0]) {
            let (name, phone) = splitCounterpartyAndPhone(captures[1])
            return makeTransaction(
                refCode: refCode,
                amount: amount,
                cost: cost,
                balance: balance,
                counterparty: name,
                accountNumber: phone,
                date: date,
                type: .sendMoney,
                direction: .expense,
                rawSMS: rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        return nil
    }

    // MARK: - Private Helpers

    private static func makeTransaction(
        refCode: String,
        amount: Double,
        cost: Double,
        balance: Double?,
        counterparty: String,
        accountNumber: String?,
        date: Date,
        type: MpesaTransactionType,
        direction: TransactionDirection,
        rawSMS: String
    ) -> ParsedMpesaTransaction {
        let category = CategoryClassifier.classify(
            counterparty: counterparty,
            accountNumber: accountNumber,
            type: type,
            direction: direction
        )
        return ParsedMpesaTransaction(
            referenceCode: refCode,
            amount: amount,
            transactionCost: cost,
            balanceAfter: balance,
            counterparty: counterparty,
            accountNumber: accountNumber,
            date: date,
            type: type,
            direction: direction,
            category: category,
            rawSMS: rawSMS
        )
    }

    private static func extractBalance(from text: String) -> Double? {
        guard let str = firstMatch(in: text, pattern: #"(?:New\s+)?M-PESA balance is\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)"#) else {
            return nil
        }
        return parseMoney(str)
    }

    private static func extractTransactionCost(from text: String) -> Double {
        guard let str = firstMatch(in: text, pattern: #"Transaction cost,?\s+Ksh\s*([\d,]+(?:\.\d{1,2})?)"#) else {
            return 0
        }
        return parseMoney(str) ?? 0
    }

    private static func extractDate(from text: String) -> Date? {
        guard let groups = allGroups(in: text, pattern: #"on\s+(\d{1,2}/\d{1,2}/\d{2,4})\s+at\s+(\d{1,2}:\d{2}\s*[AP]M)"#),
              groups.count >= 2 else {
            return nil
        }

        let datePart = groups[0]
        let timePart = groups[1].replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let combined = "\(datePart) \(timePart)"

        let formats = ["d/M/yy h:mm a", "dd/MM/yy h:mm a", "d/M/yyyy h:mm a", "dd/MM/yyyy h:mm a"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = nairobiTimeZone

        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: combined) {
                return date
            }
        }
        return nil
    }

    private static func parseMoney(_ value: String) -> Double? {
        let stripped = value.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
        return Double(stripped)
    }

    private static func cleanCounterparty(_ raw: String) -> String {
        let trimmed = raw
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,")))
        return trimmed
            .split(separator: " ")
            .map { word -> String in
                let upper = word.uppercased()
                if ["KPLC", "KCB", "ATM", "KFC", "MMF", "SGR", "JTL", "NCBA", "DTB", "I&M", "M-PESA", "M-SHWARI"].contains(upper) {
                    return upper
                }
                return word.capitalized
            }
            .joined(separator: " ")
    }

    private static func splitCounterpartyAndPhone(_ raw: String) -> (String, String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let captures = allGroups(in: trimmed, pattern: #"^(.+?)\s+((?:\+?254|0)\d{8,9})$"#), captures.count >= 2 {
            return (cleanCounterparty(captures[0]), captures[1])
        }
        return (cleanCounterparty(trimmed), nil)
    }

    private static func splitAgentCode(_ raw: String) -> (String, String?) {
        if let captures = allGroups(in: raw, pattern: #"^(\d{4,8})\s*-\s*(.+)$"#), captures.count >= 2 {
            return (cleanCounterparty(captures[1]), captures[0])
        }
        return (cleanCounterparty(raw), nil)
    }

    private static func firstMatch(in text: String, pattern: String) -> String? {
        allGroups(in: text, pattern: pattern)?.first
    }

    private static func allGroups(in text: String, pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)),
              match.numberOfRanges > 1 else {
            return nil
        }
        return (1..<match.numberOfRanges).map { idx in
            let range = match.range(at: idx)
            guard range.location != NSNotFound else { return "" }
            return nsText.substring(with: range)
        }
    }
}
