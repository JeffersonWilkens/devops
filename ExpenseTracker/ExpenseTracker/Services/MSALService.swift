// Replace kClientId with your Azure AD App Registration Client ID.
// MSAL is added via Swift Package Manager — see README for setup steps.

#if canImport(MSAL)
import MSAL
#endif
import Foundation

final class MSALService: ObservableObject {
    static let shared = MSALService()

    static let kClientId    = "YOUR_CLIENT_ID_HERE"
    static let kTenantId    = "common"
    static let kRedirectUri = "msauth.com.expensetracker.app://auth"
    static let kScopes      = ["Files.ReadWrite", "offline_access"]

    @Published var isSignedIn: Bool = false
    @Published var userDisplayName: String = ""

    private init() {
        isSignedIn = KeychainService.shared.load(for: KeychainService.Key.msalAccountId) != nil
    }

    // MARK: - Public

    func signIn(completion: @escaping (Result<String, Error>) -> Void) {
        #if canImport(MSAL)
        guard let app = try? buildApp() else {
            completion(.failure(AppAuthError.configurationError)); return
        }
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = windowScene.windows.first?.rootViewController else {
            completion(.failure(AppAuthError.noViewController)); return
        }
        let webParams = MSALWebviewParameters(authPresentationViewController: rootVC)
        let params = MSALInteractiveTokenParameters(scopes: Self.kScopes, webviewParameters: webParams)
        app.acquireToken(with: params) { [weak self] result, error in
            if let error { completion(.failure(error)); return }
            guard let result else { completion(.failure(AppAuthError.noResult)); return }
            DispatchQueue.main.async { self?.handleResult(result) }
            completion(.success(result.accessToken))
        }
        #else
        completion(.failure(AppAuthError.sdkNotLinked))
        #endif
    }

    func acquireTokenSilent(completion: @escaping (Result<String, Error>) -> Void) {
        #if canImport(MSAL)
        guard let app = try? buildApp() else {
            completion(.failure(AppAuthError.configurationError)); return
        }
        guard let account = (try? app.allAccounts())?.first else {
            signIn(completion: completion); return
        }
        let params = MSALSilentTokenParameters(scopes: Self.kScopes, account: account)
        app.acquireTokenSilent(with: params) { [weak self] result, error in
            if let error {
                let ns = error as NSError
                if ns.domain == MSALErrorDomain {
                    DispatchQueue.main.async { self?.signIn(completion: completion) }
                } else {
                    completion(.failure(error))
                }
                return
            }
            guard let result else { completion(.failure(AppAuthError.noResult)); return }
            DispatchQueue.main.async { self?.handleResult(result) }
            completion(.success(result.accessToken))
        }
        #else
        completion(.failure(AppAuthError.sdkNotLinked))
        #endif
    }

    func signOut() {
        #if canImport(MSAL)
        if let app = try? buildApp(), let account = (try? app.allAccounts())?.first {
            try? app.remove(account)
        }
        #endif
        KeychainService.shared.clearAll()
        DispatchQueue.main.async {
            self.isSignedIn = false
            self.userDisplayName = ""
        }
    }

    // MARK: - Private helpers (MSAL-only)

    #if canImport(MSAL)
    private func buildApp() throws -> MSALPublicClientApplication {
        let authority = try MSALAADAuthority(
            url: URL(string: "https://login.microsoftonline.com/\(Self.kTenantId)")!
        )
        let config = MSALPublicClientApplicationConfig(
            clientId: Self.kClientId,
            redirectUri: Self.kRedirectUri,
            authority: authority
        )
        return try MSALPublicClientApplication(configuration: config)
    }

    private func handleResult(_ result: MSALResult) {
        isSignedIn = true
        userDisplayName = result.account.username ?? ""
        KeychainService.shared.save(result.account.identifier ?? "", for: KeychainService.Key.msalAccountId)
    }
    #endif
}

enum AppAuthError: LocalizedError {
    case sdkNotLinked, configurationError, noViewController, noResult

    var errorDescription: String? {
        switch self {
        case .sdkNotLinked:       return "MSAL SDK not linked — add via Swift Package Manager."
        case .configurationError: return "MSAL configuration error. Check the client ID in MSALService.swift."
        case .noViewController:   return "No root view controller available for authentication."
        case .noResult:           return "No token result returned from MSAL."
        }
    }
}
