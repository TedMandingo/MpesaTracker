# M-Pesa Pulse — iOS Personal Finance Tracker for Safaricom M-Pesa

A native **iPhone** SwiftUI app (iOS 17+, SwiftData, Swift Charts, AppIntents) built specifically for monitoring **Safaricom M-Pesa (Kenya)** SMS transactions privately on-device.

## How SMS Capture Works on iPhone (iOS Sandbox)

Apple's iOS security model does **not** allow third-party apps to read your Messages inbox directly (unlike Android's `READ_SMS`). Instead, M-Pesa Pulse uses Apple's official **AppIntents + iOS Shortcuts Personal Automation** so every incoming Safaricom M-Pesa SMS is logged **automatically in the background** with zero cloud servers:

1. Build & install **M-Pesa Pulse** on your iPhone using Xcode 15.4+.
2. Open Apple's built-in **Shortcuts** app → tap **Automation** → **`+`**.
3. Tap **Message**:
   - **Sender**: `MPESA` (or **Message Contains**: `Confirmed.`)
   - Select **Run Immediately** (so it runs silently when an SMS arrives)
4. Tap **Next** → **New Blank Automation** → search for **Log M-Pesa SMS** (under *M-Pesa Pulse*).
5. Set the **M-Pesa SMS Text** parameter to **Shortcut Input** and tap **Done**.

You can also:
- **Bulk-paste** historical Safaricom M-Pesa SMS messages in the **SMS Sync** tab or **`+`** button.
- Trigger via URL scheme: `mpesapulse://log?sms=<URL-encoded SMS>`.
- Ask Siri: *"Check M-Pesa spending in M-Pesa Pulse"*.

## Supported Safaricom M-Pesa SMS Formats

- **Receive Money** (`Confirmed.You have received Ksh... from ...`)
- **Send Money / Pochi la Biashara** (`Ksh... sent to ...`)
- **Paybill** (`Ksh... sent/paid to ... for account ...`)
- **Buy Goods / Till** (`Ksh... paid to ...`)
- **Agent / ATM Withdrawal** (`Withdraw Ksh... from 123456 - AGENT`)
- **Agent Cash Deposit** (`Give Ksh... cash to ...`)
- **Airtime Purchase** (`You bought Ksh... of airtime ...`)
- **Fuliza Overdraft & Repayment**
- **M-Shwari / KCB M-Pesa Transfers**
- **Reversals**

All transactions are automatically **deduplicated** by their 10-character Safaricom reference code (e.g., `UB45XY7890`) and auto-categorized for Kenyan merchants (Naivas, Quickmart, Carrefour, KPLC, Safaricom Home Fibre, TotalEnergies, Uber, Java House, Goodlife Pharmacy, M-Shwari, etc.).

## Running in Xcode

1. Open `MpesaTracker.xcodeproj` in **Xcode 15.4 or newer** on macOS.
2. Select your Apple Developer signing team under **Signing & Capabilities** (or run directly on an iPhone Simulator).
3. Press **⌘R** to build and launch, or **⌘U** to run the unit tests in `MpesaTrackerTests`.
