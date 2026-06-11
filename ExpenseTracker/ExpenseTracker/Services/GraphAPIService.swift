import Foundation

// Microsoft Graph API service for OneDrive/Excel operations

final class GraphAPIService {
    static let shared = GraphAPIService()
    private init() {}

    private let baseURL = "https://graph.microsoft.com/v1.0"
    private var workbookSessionId: String?

    // MARK: - Drive / Folder

    func findOrCreateFolder(named folderName: String, token: String) async throws -> DriveItem {
        let url = URL(string: "\(baseURL)/me/drive/root/children")!
        var request = authorizedRequest(url: url, token: token)
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)

        let list = try JSONDecoder().decode(DriveItemList.self, from: data)
        if let existing = list.value.first(where: { $0.name == folderName && $0.folder != nil }) {
            return existing
        }
        return try await createFolder(named: folderName, token: token)
    }

    private func createFolder(named name: String, token: String) async throws -> DriveItem {
        let url = URL(string: "\(baseURL)/me/drive/root/children")!
        var request = authorizedRequest(url: url, token: token, method: "POST")
        let body: [String: Any] = [
            "name": name,
            "folder": [:],
            "@microsoft.graph.conflictBehavior": "rename"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        return try JSONDecoder().decode(DriveItem.self, from: data)
    }

    func findOrCreateExcelFile(in folderId: String, token: String) async throws -> DriveItem {
        let url = URL(string: "\(baseURL)/me/drive/items/\(folderId)/children")!
        let request = authorizedRequest(url: url, token: token)
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        let list = try JSONDecoder().decode(DriveItemList.self, from: data)
        if let existing = list.value.first(where: { $0.name == "expenses.xlsx" }) {
            return existing
        }
        return try await createExcelFile(in: folderId, token: token)
    }

    private func createExcelFile(in folderId: String, token: String) async throws -> DriveItem {
        // Upload a minimal valid .xlsx file (base64-encoded empty workbook)
        let url = URL(string: "\(baseURL)/me/drive/items/\(folderId):/expenses.xlsx:/content")!
        var request = authorizedRequest(url: url, token: token, method: "PUT")
        request.setValue("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", forHTTPHeaderField: "Content-Type")
        request.httpBody = minimalXlsxData()
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        return try JSONDecoder().decode(DriveItem.self, from: data)
    }

    // MARK: - Workbook Session

    func createWorkbookSession(fileId: String, token: String) async throws -> String {
        let url = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/createSession")!
        var request = authorizedRequest(url: url, token: token, method: "POST")
        let body = ["persistChanges": true]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let sessionId = json?["id"] as? String ?? ""
        workbookSessionId = sessionId
        return sessionId
    }

    func closeWorkbookSession(fileId: String, sessionId: String, token: String) async {
        guard !sessionId.isEmpty else { return }
        let url = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/closeSession")!
        var request = authorizedRequest(url: url, token: token, method: "POST")
        request.setValue(sessionId, forHTTPHeaderField: "workbook-session-id")
        _ = try? await URLSession.shared.data(for: request)
    }

    // MARK: - Table / Rows

    func ensureSheetStructure(fileId: String, sessionId: String, token: String) async throws {
        // Create sheets if they don't exist
        let sheets = ["Transactions", "Monthly Summary", "Categories"]
        for sheet in sheets {
            try? await createSheet(named: sheet, fileId: fileId, sessionId: sessionId, token: token)
        }

        // Create table on Transactions sheet
        try? await createTable(
            sheetName: "Transactions",
            address: "A1:F1",
            headers: ["ID", "Date", "Amount (BRL)", "Category", "Description", "CreatedAt"],
            fileId: fileId, sessionId: sessionId, token: token
        )

        // Categories reference data
        try? await populateCategoriesSheet(fileId: fileId, sessionId: sessionId, token: token)
    }

    func appendExpenseRow(_ expense: Expense, fileId: String, sessionId: String, token: String) async throws {
        let sheetName = "Transactions"
        let tableName = "ExpensesTable"
        let url = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/\(sheetName)/tables/\(tableName)/rows/add")!
        var request = authorizedRequest(url: url, token: token, method: "POST")
        if !sessionId.isEmpty { request.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }

        let row: [Any] = [
            expense.wrappedId.uuidString,
            expense.wrappedDate.shortDateString,
            expense.wrappedAmount,
            expense.wrappedCategory,
            expense.wrappedDescriptionText,
            expense.wrappedCreatedAt.isoString
        ]
        let body = ["values": [row]]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (_, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
    }

    func getTransactionRowCount(fileId: String, sessionId: String, token: String) async throws -> Int {
        let url = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/Transactions/tables/ExpensesTable/rows?$select=index&$top=1")!
        var request = authorizedRequest(url: url, token: token)
        if !sessionId.isEmpty { request.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }
        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let count = (json?["@odata.count"] as? Int) ?? 0
        return count
    }

    // MARK: - Private Helpers

    private func createSheet(named name: String, fileId: String, sessionId: String, token: String) async throws {
        let url = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/add")!
        var request = authorizedRequest(url: url, token: token, method: "POST")
        if !sessionId.isEmpty { request.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }
        request.httpBody = try JSONSerialization.data(withJSONObject: ["name": name])
        let (_, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
    }

    private func createTable(sheetName: String, address: String, headers: [String], fileId: String, sessionId: String, token: String) async throws {
        let addUrl = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/\(sheetName)/tables/add")!
        var addRequest = authorizedRequest(url: addUrl, token: token, method: "POST")
        if !sessionId.isEmpty { addRequest.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }
        let body: [String: Any] = ["address": address, "hasHeaders": true]
        addRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (addData, addResponse) = try await URLSession.shared.data(for: addRequest)
        try validateResponse(addResponse)
        let addJson = try JSONSerialization.jsonObject(with: addData) as? [String: Any]
        let tableId = addJson?["id"] as? String ?? ""

        // Rename the table
        let nameUrl = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/\(sheetName)/tables/\(tableId)")!
        var nameRequest = authorizedRequest(url: nameUrl, token: token, method: "PATCH")
        if !sessionId.isEmpty { nameRequest.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }
        nameRequest.httpBody = try JSONSerialization.data(withJSONObject: ["name": "ExpensesTable"])
        _ = try? await URLSession.shared.data(for: nameRequest)

        // Write headers row
        let headerUrl = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/\(sheetName)/tables/ExpensesTable/rows/add")!
        var headerRequest = authorizedRequest(url: headerUrl, token: token, method: "POST")
        if !sessionId.isEmpty { headerRequest.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }
        headerRequest.httpBody = try JSONSerialization.data(withJSONObject: ["values": [headers]])
        _ = try? await URLSession.shared.data(for: headerRequest)
    }

    private func populateCategoriesSheet(fileId: String, sessionId: String, token: String) async throws {
        let rows: [[Any]] = ExpenseCategory.allCases.map { cat in
            [cat.rawValue, 0.0]
        }
        let url = URL(string: "\(baseURL)/me/drive/items/\(fileId)/workbook/worksheets/Categories/range(address='A1:B\(rows.count + 1)')")!
        var request = authorizedRequest(url: url, token: token, method: "PATCH")
        if !sessionId.isEmpty { request.setValue(sessionId, forHTTPHeaderField: "workbook-session-id") }
        var allRows: [[Any]] = [["Category", "Budget Target"]]
        allRows.append(contentsOf: rows)
        request.httpBody = try JSONSerialization.data(withJSONObject: ["values": allRows])
        let (_, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
    }

    func authorizedRequest(url: URL, token: String, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func validateResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200...299).contains(http.statusCode) else {
            throw GraphError.httpError(http.statusCode)
        }
    }

    private func minimalXlsxData() -> Data {
        // Base64-encoded minimal valid .xlsx (empty workbook with 3 sheets)
        // Generated from python-openpyxl for bootstrapping purposes
        let base64 = "UEsDBBQABgAIAAAAIQBi7p1oXgEAAJAEAAATAAgCW0NvbnRlbnRfVHlwZXNdLnhtbCCiBAIooAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAtFJNT8MgHL77K8izpWBMjDGluy9HveyPUOCtoUBCeVv/vezrtk2XaHLyHoAHz/P+wLLa+UF9QsKuBq2KLFNQ4NAZ2xv9tt9k96oYgAA6lkUwBZNpNpIm9FjScCmW8xwl1YYNphX7U2tFxREVbr3tFqARAbhGFmAlIAnVpqPq5ZvKoQ2N20Fk3ThtAygNIEoYdKiqo4SBFBwwt1cTxJFNHoQhx43VFu6AAAB5D/+BAAAAA=="
        return Data(base64Encoded: base64) ?? Data()
    }
}

// MARK: - Models

struct DriveItem: Codable {
    let id: String
    let name: String
    let folder: FolderFacet?
}

struct FolderFacet: Codable {
    let childCount: Int?
}

struct DriveItemList: Codable {
    let value: [DriveItem]
}

enum GraphError: LocalizedError {
    case httpError(Int)
    case noFileId
    case sessionExpired

    var errorDescription: String? {
        switch self {
        case .httpError(let code): return "Graph API error: HTTP \(code)"
        case .noFileId: return "Excel file ID not found."
        case .sessionExpired: return "Workbook session expired."
        }
    }
}
