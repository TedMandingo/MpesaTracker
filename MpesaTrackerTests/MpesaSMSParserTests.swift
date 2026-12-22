import XCTest
@testable import MpesaTracker

final class MpesaSMSParserTests: XCTestCase {
    func testParseSendMoneySMS() {
        let sms = "UB45XY7890 Confirmed. Ksh1,500.00 sent to JOHN KAMAU 0712345678 on 22/12/26 at 2:15 PM. New M-PESA balance is Ksh14,320.50. Transaction cost, Ksh23.00. Amount you can transact within the day is 498,500.00."
        let tx = MpesaSMSParser.parseSingle(sms)

        XCTAssertNotNil(tx)
        XCTAssertEqual(tx?.referenceCode, "UB45XY7890")
        XCTAssertEqual(tx?.amount, 1500.00)
        XCTAssertEqual(tx?.transactionCost, 23.00)
        XCTAssertEqual(tx?.balanceAfter, 14320.50)
        XCTAssertEqual(tx?.counterparty, "John Kamau")
        XCTAssertEqual(tx?.accountNumber, "0712345678")
        XCTAssertEqual(tx?.type, .sendMoney)
        XCTAssertEqual(tx?.direction, .expense)
        XCTAssertEqual(tx?.category, .transfers)
    }

    func testParseReceiveMoneyNoSpaceAfterConfirmed() {
        let sms = "UB45XY7891 Confirmed.You have received Ksh25,000.00 from MARY OTIENO 0722123456 on 22/12/26 at 10:05 AM New M-PESA balance is Ksh39,320.50."
        let tx = MpesaSMSParser.parseSingle(sms)

        XCTAssertNotNil(tx)
        XCTAssertEqual(tx?.referenceCode, "UB45XY7891")
        XCTAssertEqual(tx?.amount, 25000.00)
        XCTAssertEqual(tx?.balanceAfter, 39320.50)
        XCTAssertEqual(tx?.counterparty, "Mary Otieno")
        XCTAssertEqual(tx?.type, .receive)
        XCTAssertEqual(tx?.direction, .income)
        XCTAssertEqual(tx?.category, .income)
    }

    func testParsePaybillKPLC() {
        let sms = "UB45XY7892 Confirmed. Ksh3,450.00 sent to KPLC PREPAID for account 14253647589 on 21/12/26 at 6:42 PM New M-PESA balance is Ksh10,847.50. Transaction cost, Ksh23.00."
        let tx = MpesaSMSParser.parseSingle(sms)

        XCTAssertNotNil(tx)
        XCTAssertEqual(tx?.type, .paybill)
        XCTAssertEqual(tx?.counterparty, "KPLC Prepaid")
        XCTAssertEqual(tx?.accountNumber, "14253647589")
        XCTAssertEqual(tx?.category, .utilities)
    }

    func testParseBuyGoodsTillNaivas() {
        let sms = "UB45XY7893 Confirmed. Ksh850.00 paid to NAIVAS SUPERMARKET WESTLANDS. on 21/12/26 at 1:18 PM.New M-PESA balance is Ksh9,997.50. Transaction cost, Ksh0.00."
        let tx = MpesaSMSParser.parseSingle(sms)

        XCTAssertNotNil(tx)
        XCTAssertEqual(tx?.type, .buyGoods)
        XCTAssertEqual(tx?.amount, 850.00)
        XCTAssertEqual(tx?.category, .groceries)
    }

    func testParseAgentWithdrawal() {
        let sms = "UB45XY7894 Confirmed.on 20/12/26 at 4:30 PMWithdraw Ksh2,000.00 from 123456 - JUMBO VENTURES AGENCY KILELESHWA New M-PESA balance is Ksh7,968.50. Transaction cost, Ksh29.00."
        let tx = MpesaSMSParser.parseSingle(sms)

        XCTAssertNotNil(tx)
        XCTAssertEqual(tx?.type, .withdraw)
        XCTAssertEqual(tx?.amount, 2000.00)
        XCTAssertEqual(tx?.transactionCost, 29.00)
        XCTAssertEqual(tx?.accountNumber, "123456")
        XCTAssertEqual(tx?.category, .cash)
    }

    func testParseAirtimeAndMShwariAndFulizaAndReversal() {
        let airtime = MpesaSMSParser.parseSingle("UB45XY7896 Confirmed. You bought Ksh100.00 of airtime on 18/12/26 at 8:05 AM.New M-PESA balance is Ksh12,868.50. Transaction cost, Ksh0.00.")
        XCTAssertEqual(airtime?.type, .airtime)
        XCTAssertEqual(airtime?.category, .airtime)

        let mshwari = MpesaSMSParser.parseSingle("UB45XY7899 Confirmed. Ksh2,000.00 transferred to M-Shwari account on 17/12/26 at 9:00 AM. M-PESA balance is Ksh10,868.50.")
        XCTAssertEqual(mshwari?.type, .savingsDeposit)
        XCTAssertEqual(mshwari?.direction, .transfer)
        XCTAssertEqual(mshwari?.category, .savings)

        let fulizaRepay = MpesaSMSParser.parseSingle("UB45XY7898 Confirmed. Ksh 505.00 from your M-PESA has been used to fully pay your outstanding Fuliza M-PESA. Your available Fuliza M-PESA limit is Ksh 15,000.00. M-PESA balance is Ksh4,495.00.")
        XCTAssertEqual(fulizaRepay?.type, .fulizaRepayment)
        XCTAssertEqual(fulizaRepay?.amount, 505.00)

        let reversal = MpesaSMSParser.parseSingle("UB45XY7901 Confirmed. Reversal of transaction UB45XY7890 has been completed successfully on 22/12/26 at 3:00 PM. Ksh1,500.00 is credited to your M-PESA account. New M-PESA balance is Ksh15,820.50.")
        XCTAssertEqual(reversal?.type, .reversal)
        XCTAssertEqual(reversal?.direction, .income)
    }

    func testParseBulkSampleMessagesDeduplicated() {
        let parsed = MpesaSMSParser.parseMultiple(SampleMpesaData.bulkSampleText)
        XCTAssertEqual(parsed.count, SampleMpesaData.sampleSMSMessages.count)
    }
}
