# ExpenseTracker — iOS Expense Tracking App

A native SwiftUI expense tracking app with OneDrive/Excel sync, built for daily personal finance use in BRL (Brazilian Real).

---

## Project Structure

```
ExpenseTracker/
├── ExpenseTracker.xcodeproj/       Xcode project
└── ExpenseTracker/
    ├── App/
    │   ├── ExpenseTrackerApp.swift  @main entry point, seeds Core Data
    │   └── ContentView.swift        Tab bar controller
    ├── Models/
    │   ├── ExpenseCategory.swift    Category enum (icon, color)
    │   ├── Expense+Extensions.swift Core Data entity helpers
    │   └── ExpenseTracker.xcdatamodeld  Core Data model
    ├── ViewModels/
    │   ├── ExpenseViewModel.swift   Add-expense form logic
    │   ├── DashboardViewModel.swift Monthly totals, chart data
    │   ├── HistoryViewModel.swift   Search + filter logic
    │   ├── BudgetViewModel.swift    Budget CRUD + progress
    │   └── OneDriveViewModel.swift  MSAL sign-in, folder picker
    ├── Views/
    │   ├── Home/HomeView.swift              Dashboard + charts
    │   ├── AddExpense/AddExpenseView.swift  Quick-add form
    │   ├── History/HistoryView.swift        Full list + filters
    │   ├── Budget/BudgetView.swift          Budget settings
    │   ├── Settings/SettingsView.swift      Sync status, sign-out
    │   ├── Settings/OneDriveSetupView.swift MSAL sign-in UI
    │   └── Components/                      Shared UI components
    ├── Services/
    │   ├── CoreDataManager.swift    CRUD, seed data, sync queue
    │   ├── MSALService.swift        MSAL token acquisition
    │   ├── GraphAPIService.swift    Microsoft Graph / Excel API
    │   ├── SyncService.swift        Orchestrates append-row sync
    │   ├── NetworkMonitor.swift     NWPathMonitor wrapper
    │   └── KeychainService.swift    Secure storage for tokens + IDs
    └── Utilities/
        ├── CurrencyFormatter.swift  BRL number formatting
        └── DateExtensions.swift     Date helpers
```

---

## Requirements

- Xcode 15+
- iOS 16+ deployment target
- Apple Developer account (free tier is fine for Simulator)

---

## How to Run

1. **Clone / open the project**
   ```bash
   open ExpenseTracker.xcodeproj
   ```

2. **Resolve Swift Packages** — Xcode resolves MSAL automatically on first open  
   *(File → Packages → Resolve Package Versions if needed)*

3. **Set your Team** — In the target's Signing & Capabilities tab, select your Apple ID team

4. **Run on Simulator** — Select any iPhone simulator (iOS 16+) and press ▶

The app launches with 20 seed transactions across 3 months so all screens show real data immediately.

---

## Azure AD App Registration (for OneDrive sync)

To enable real OneDrive sync you must register the app in Azure AD:

### Step-by-step

1. Go to [portal.azure.com](https://portal.azure.com) → **Azure Active Directory** → **App registrations** → **New registration**

2. Fill in:
   | Field | Value |
   |-------|-------|
   | Name | ExpenseTracker iOS |
   | Supported account types | Accounts in any organizational directory and personal Microsoft accounts |
   | Redirect URI | Select **Public client/native (mobile & desktop)**, enter `msauth.com.expensetracker.app://auth` |

3. Click **Register**

4. Copy the **Application (client) ID**

5. Open `ExpenseTracker/Services/MSALService.swift` and replace:
   ```swift
   static let kClientId = "YOUR_CLIENT_ID_HERE"
   ```
   with your actual client ID.

### Required API Permissions

In the Azure AD app registration, go to **API Permissions** → **Add a permission** → **Microsoft Graph** → **Delegated permissions** and add:

| Permission | Reason |
|------------|--------|
| `Files.ReadWrite` | Read and write OneDrive files (expenses.xlsx) |
| `offline_access` | Silent token refresh without user interaction |

Click **Grant admin consent** if you have admin rights (not required for personal accounts).

---

## OneDrive / Excel File Structure

`expenses.xlsx` is created automatically at first sync in the folder you choose.

| Sheet | Columns |
|-------|---------|
| **Transactions** | ID · Date · Amount (BRL) · Category · Description · CreatedAt |
| **Monthly Summary** | Month · Total Spent · Budget · Remaining · Top Category |
| **Categories** | Category · Budget Target |

Rows are **appended** via Graph API — the file is never overwritten wholesale.

---

## Sync Behavior

| Scenario | Behavior |
|----------|----------|
| New expense saved | Queued in Core Data `SyncQueueItem`; synced immediately if online |
| App offline | Queue persists; NWPathMonitor triggers sync when connection returns |
| App launch | Lightweight row-count check; alerts if local > remote count |
| Manual sync | "Sincronizar Agora" button in Settings |
| Sign-out | Tokens cleared from Keychain; local data preserved |

---

## Graph API Endpoints Used

```
GET  /me/drive/root/children                           List root folders
PUT  /me/drive/items/{folderId}:/{name}:/content       Create Excel file
POST /me/drive/items/{fileId}/workbook/createSession   Open workbook session
POST /me/drive/items/{fileId}/workbook/worksheets/add  Create sheet
POST .../tables/{tableId}/rows/add                     Append expense row
GET  .../tables/{tableId}/rows?$select=index           Row count check
POST /me/drive/items/{fileId}/workbook/closeSession    Close session
```

---

## Architecture Decisions

- **Core Data is the source of truth** — the app works fully offline; OneDrive is a secondary backup layer
- **MVVM** — each screen has a dedicated `@StateObject` ViewModel; services are singletons accessed via `.shared`
- **`@MainActor` ViewModels** — all UI updates happen on the main actor; async Graph API calls are awaited inside `Task {}`
- **Append-only sync** — rows are only added to the Excel table, never modified or deleted remotely (keeps sync simple and safe)
- **MSAL conditional compilation** — `#if canImport(MSAL)` lets the file compile even before the SPM package is resolved; the app still works in offline-only mode without Azure credentials
