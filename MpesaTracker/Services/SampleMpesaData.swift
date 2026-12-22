import Foundation

/// Realistic Safaricom Kenya M-Pesa SMS messages for previewing and testing the app on Simulator or first launch.
enum SampleMpesaData {
    static let sampleSMSMessages: [String] = [
        "UB45AA1001 Confirmed.You have received Ksh85,000.00 from KCB BANK SALARY BULK on 02/12/26 at 8:30 AM New M-PESA balance is Ksh92,450.00. Separate personal and business funds through Pochi la Biashara.",
        "UB45AA1002 Confirmed. Ksh28,000.00 sent to KILIMANI RESIDENCE MANAGEMENT for account APT-B4 on 03/12/26 at 9:15 AM New M-PESA balance is Ksh64,345.00. Transaction cost, Ksh105.00. Amount you can transact within the day is 472,000.00.",
        "UB45AA1003 Confirmed. Ksh3,450.00 sent to KPLC PREPAID for account 14253647589 on 05/12/26 at 6:42 PM New M-PESA balance is Ksh60,872.00. Transaction cost, Ksh23.00. Amount you can transact within the day is 496,550.00.",
        "UB45AA1004 Confirmed. Ksh4,299.00 sent to SAFARICOM HOME FIBRE for account 254712345678 on 06/12/26 at 10:12 AM New M-PESA balance is Ksh56,550.00. Transaction cost, Ksh23.00.",
        "UB45AA1005 Confirmed. Ksh5,420.00 paid to NAIVAS SUPERMARKET WESTLANDS. on 08/12/26 at 5:22 PM.New M-PESA balance is Ksh51,130.00. Transaction cost, Ksh0.00.",
        "UB45AA1006 Confirmed. Ksh10,000.00 transferred to M-Shwari account on 10/12/26 at 7:45 AM. M-PESA balance is Ksh41,130.00. M-Shwari balance is Ksh42,400.00. Transaction cost Ksh0.00.",
        "UB45AA1007 Confirmed. Ksh2,850.00 paid to TOTALENERGIES ARGWINGS KODHEK. on 12/12/26 at 4:10 PM.New M-PESA balance is Ksh38,280.00. Transaction cost, Ksh0.00.",
        "UB45AA1008 Confirmed. Ksh1,650.00 paid to JAVA HOUSE YAYA CENTRE. on 14/12/26 at 1:05 PM.New M-PESA balance is Ksh36,630.00. Transaction cost, Ksh0.00.",
        "UB45AA1009 Confirmed. Ksh3,500.00 sent to GRACE WANJIKU 0722987654 on 15/12/26 at 3:40 PM. New M-PESA balance is Ksh33,073.00. Transaction cost, Ksh57.00.",
        "UB45AA1010 Confirmed. You bought Ksh500.00 of airtime on 16/12/26 at 8:05 AM.New M-PESA balance is Ksh32,573.00. Transaction cost, Ksh0.00.",
        "UB45AA1011 Confirmed.on 17/12/26 at 4:30 PMWithdraw Ksh2,000.00 from 123456 - JUMBO VENTURES AGENCY KILELESHWA New M-PESA balance is Ksh30,544.00. Transaction cost, Ksh29.00.",
        "UB45AA1012 Confirmed. Ksh2,180.00 paid to QUICKMART KILIMANI. on 19/12/26 at 6:18 PM.New M-PESA balance is Ksh28,364.00. Transaction cost, Ksh0.00.",
        "UB45AA1013 Confirmed. Ksh1,240.00 paid to GOODLIFE PHARMACY SARIT. on 20/12/26 at 11:50 AM.New M-PESA balance is Ksh27,124.00. Transaction cost, Ksh0.00.",
        "UB45AA1014 Confirmed.You have received Ksh6,500.00 from BRIAN OCHIENG 0711223344 on 21/12/26 at 2:14 PM New M-PESA balance is Ksh33,624.00.",
        "UB45AA1015 Confirmed. Ksh950.00 paid to UBER KENYA TRIP. on 22/12/26 at 9:12 AM.New M-PESA balance is Ksh32,674.00. Transaction cost, Ksh0.00."
    ]

    static var bulkSampleText: String {
        sampleSMSMessages.joined(separator: "\n\n")
    }
}
