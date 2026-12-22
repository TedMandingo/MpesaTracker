import Foundation

/// Rule-based categorizer tuned for common Kenyan merchants, paybills, and Safaricom M-Pesa types.
enum CategoryClassifier {
    static func classify(
        counterparty: String,
        accountNumber: String?,
        type: MpesaTransactionType,
        direction: TransactionDirection
    ) -> ExpenseCategory {
        if direction == .income {
            return .income
        }

        switch type {
        case .airtime:
            return .airtime
        case .withdraw:
            return .cash
        case .fulizaLoan, .fulizaRepayment:
            return .fuliza
        case .savingsDeposit, .savingsWithdraw:
            return .savings
        default:
            break
        }

        let haystack = "\(counterparty) \(accountNumber ?? "")".lowercased()

        let rules: [(ExpenseCategory, [String])] = [
            (.groceries, [
                "naivas", "quickmart", "carrefour", "chandarana", "cleanshelf",
                "tuskys", "mathai", "magunas", "zucchini", "supermarket", "mart", "grocer", "butchery", "mama mboga"
            ]),
            (.utilities, [
                "kplc", "kenya power", "nairobi water", "water", "zuku", "safaricom home",
                "faiba", "jtl", "starlink", "dstv", "gotv", "showmax", "netflix", "spotify", "icloud", "wifi", "fibre"
            ]),
            (.transport, [
                "uber", "bolt", "little cab", "faras", "totalenergies", "total ", "rubis",
                "shell", "vivo", "ola energy", "petrol", "fuel", "super metro", "sgr", "kenya railways", "matatu", "parking", "expressway"
            ]),
            (.dining, [
                "java house", "artcaffe", "kfc", "chicken inn", "pizza inn", "galito",
                "dominos", "glovo", "uber eats", "jumia food", "cafe", "coffee", "restaurant", "hotel", "bistro", "bakery", "grill", "nyama"
            ]),
            (.health, [
                "goodlife", "pharmacy", "chemist", "hospital", "clinic", "aga khan",
                "nairobi hospital", "gertrude", "mp shah", "med", "dental", "optical", "sha ", "nhif"
            ]),
            (.rent, [
                "rent", "estate", "apartments", "properties", "landlord", "housing", "caretaker", "service charge"
            ]),
            (.savings, [
                "m-shwari", "mshwari", "kcb mpesa", "kcb m-pesa", "ziidi", "mali",
                "mmf", "cic ", "sanlam", "etica", "britam", "old mutual", "sacco", "chama", "stima sacco", "mansa"
            ]),
            (.shopping, [
                "jumia", "kilimall", "bata", "lc waikiki", "miniso", "woolworths",
                "mr price", "decathlon", "electronics", "boutique", "hardware", "bookshop", "text book"
            ]),
            (.airtime, [
                "safaricom", "airtel", "telkom", "bundles", "airtime", "tunukiwa"
            ])
        ]

        for (category, keywords) in rules {
            if keywords.contains(where: { haystack.contains($0) }) {
                return category
            }
        }

        if type == .sendMoney {
            return .transfers
        }
        if type == .paybill {
            return .utilities
        }
        if type == .buyGoods {
            return .shopping
        }
        return .uncategorized
    }
}
