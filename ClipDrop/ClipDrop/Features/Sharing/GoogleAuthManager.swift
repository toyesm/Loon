import Foundation
import Security

// MARK: - Google Auth Manager

@Observable
final class GoogleAuthManager {

    // MARK: - Constants

    private enum Constants {
        static let clientId = "YOUR_CLIENT_ID.apps.googleusercontent.com"
        static let tokenEndpoint = "https://oauth2.googleapis.com/token"
        static let keychainServicePrefix = "com.clipdrop.google-auth"
        static let accessTokenKey = "\(keychainServicePrefix).access-token"
        static let refreshTokenKey = "\(keychainServicePrefix).refresh-token"
        static let expirationKey = "\(keychainServicePrefix).expiration"
    }

    // MARK: - Properties

    private(set) var accessToken: String?
    private(set) var refreshToken: String?
    private(set) var tokenExpiration: Date?

    var isTokenExpired: Bool {
        guard let expiration = tokenExpiration else { return true }
        // Consider expired 60 seconds before actual expiry to avoid race conditions
        return Date() >= expiration.addingTimeInterval(-60)
    }

    var hasValidCredentials: Bool {
        accessToken != nil && refreshToken != nil
    }

    // MARK: - Initialization

    init() {
        loadTokensFromKeychain()
    }

    // MARK: - Token Storage

    func storeTokens(accessToken: String, refreshToken: String?, expiresIn: Int) {
        self.accessToken = accessToken
        self.tokenExpiration = Date().addingTimeInterval(TimeInterval(expiresIn))

        saveToKeychain(value: accessToken, forKey: Constants.accessTokenKey)

        if let refreshToken {
            self.refreshToken = refreshToken
            saveToKeychain(value: refreshToken, forKey: Constants.refreshTokenKey)
        }

        if let expiration = tokenExpiration {
            let expirationString = String(expiration.timeIntervalSince1970)
            saveToKeychain(value: expirationString, forKey: Constants.expirationKey)
        }
    }

    func clearTokens() {
        accessToken = nil
        refreshToken = nil
        tokenExpiration = nil

        deleteFromKeychain(forKey: Constants.accessTokenKey)
        deleteFromKeychain(forKey: Constants.refreshTokenKey)
        deleteFromKeychain(forKey: Constants.expirationKey)
    }

    // MARK: - Token Refresh

    func refreshAccessToken() async throws {
        guard let refreshToken else {
            throw GoogleAuthError.noRefreshToken
        }

        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Constants.clientId),
            URLQueryItem(name: "refresh_token", value: refreshToken),
            URLQueryItem(name: "grant_type", value: "refresh_token"),
        ]

        var request = URLRequest(url: URL(string: Constants.tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = components.query?.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GoogleAuthError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            throw GoogleAuthError.tokenRefreshFailed(statusCode: httpResponse.statusCode)
        }

        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)

        storeTokens(
            accessToken: tokenResponse.accessToken,
            refreshToken: tokenResponse.refreshToken ?? refreshToken,
            expiresIn: tokenResponse.expiresIn
        )
    }

    /// Returns a valid access token, refreshing first if the current one is expired.
    func validAccessToken() async throws -> String {
        if isTokenExpired {
            try await refreshAccessToken()
        }
        guard let accessToken else {
            throw GoogleAuthError.noAccessToken
        }
        return accessToken
    }

    // MARK: - Keychain Helpers

    private func loadTokensFromKeychain() {
        accessToken = loadFromKeychain(forKey: Constants.accessTokenKey)
        refreshToken = loadFromKeychain(forKey: Constants.refreshTokenKey)

        if let expirationString = loadFromKeychain(forKey: Constants.expirationKey),
           let interval = TimeInterval(expirationString) {
            tokenExpiration = Date(timeIntervalSince1970: interval)
        }
    }

    private func saveToKeychain(value: String, forKey key: String) {
        guard let data = value.data(using: .utf8) else { return }

        // Delete any existing item first
        deleteFromKeychain(forKey: key)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: key,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]

        SecItemAdd(query as CFDictionary, nil)
    }

    private func loadFromKeychain(forKey key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: key,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    private func deleteFromKeychain(forKey key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: key,
            kSecAttrAccount as String: key,
        ]

        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Supporting Types

private struct TokenResponse: Decodable {
    let accessToken: String
    let expiresIn: Int
    let refreshToken: String?
    let tokenType: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
        case tokenType = "token_type"
    }
}

enum GoogleAuthError: LocalizedError {
    case noRefreshToken
    case noAccessToken
    case invalidResponse
    case tokenRefreshFailed(statusCode: Int)

    var errorDescription: String? {
        switch self {
        case .noRefreshToken:
            return "No refresh token available. Please sign in again."
        case .noAccessToken:
            return "No access token available. Please sign in again."
        case .invalidResponse:
            return "Received an invalid response from the authentication server."
        case .tokenRefreshFailed(let statusCode):
            return "Token refresh failed with status code \(statusCode)."
        }
    }
}
