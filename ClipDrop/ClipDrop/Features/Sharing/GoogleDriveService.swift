import Foundation
import AuthenticationServices

// MARK: - Google Drive Error

enum GoogleDriveError: LocalizedError {
    case notAuthenticated
    case authenticationFailed(String)
    case uploadFailed(String)
    case folderCreationFailed
    case permissionSetFailed
    case fileNotFound
    case invalidResponse
    case cancelled
    case quotaExceeded

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Not signed in to Google Drive. Please authenticate first."
        case .authenticationFailed(let reason):
            return "Authentication failed: \(reason)"
        case .uploadFailed(let reason):
            return "Upload failed: \(reason)"
        case .folderCreationFailed:
            return "Failed to create the ClipDrop Recordings folder in Google Drive."
        case .permissionSetFailed:
            return "Failed to set sharing permissions on the uploaded file."
        case .fileNotFound:
            return "The recording file could not be found on disk."
        case .invalidResponse:
            return "Received an invalid response from Google Drive."
        case .cancelled:
            return "The operation was cancelled."
        case .quotaExceeded:
            return "Google Drive storage quota exceeded."
        }
    }
}

// MARK: - Google Drive Service

@Observable
final class GoogleDriveService {

    // MARK: - Constants

    private enum Constants {
        static let clientId = "YOUR_CLIENT_ID.apps.googleusercontent.com"
        static let redirectURI = "com.clipdrop.app:/oauth2callback"
        static let authEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
        static let tokenEndpoint = "https://oauth2.googleapis.com/token"
        static let driveUploadEndpoint = "https://www.googleapis.com/upload/drive/v3/files"
        static let driveFilesEndpoint = "https://www.googleapis.com/drive/v3/files"
        static let scopes = "https://www.googleapis.com/auth/drive.file"
        static let folderName = "ClipDrop Recordings"
        static let folderMimeType = "application/vnd.google-apps.folder"
        static let resumableUploadChunkSize = 256 * 1024 * 16 // 4 MB chunks
    }

    // MARK: - Properties

    var isAuthenticated: Bool { authManager.hasValidCredentials && !authManager.isTokenExpired }
    var uploadProgress: Double = 0.0

    private let authManager: GoogleAuthManager
    private var clipDropFolderId: String?

    // MARK: - Initialization

    init(authManager: GoogleAuthManager = GoogleAuthManager()) {
        self.authManager = authManager
    }

    // MARK: - Authentication

    @MainActor
    func authenticate() async throws {
        let codeVerifier = PKCEHelper.generateCodeVerifier()
        let codeChallenge = PKCEHelper.generateCodeChallenge(from: codeVerifier)

        var components = URLComponents(string: Constants.authEndpoint)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Constants.clientId),
            URLQueryItem(name: "redirect_uri", value: Constants.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: Constants.scopes),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
        ]

        guard let authURL = components.url else {
            throw GoogleDriveError.authenticationFailed("Failed to construct authentication URL.")
        }

        let callbackURL = try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<URL, Error>) in

            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: "com.clipdrop.app"
            ) { callbackURL, error in
                if let error {
                    if (error as NSError).code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                        continuation.resume(throwing: GoogleDriveError.cancelled)
                    } else {
                        continuation.resume(throwing: GoogleDriveError.authenticationFailed(error.localizedDescription))
                    }
                    return
                }
                guard let callbackURL else {
                    continuation.resume(throwing: GoogleDriveError.authenticationFailed("No callback URL received."))
                    return
                }
                continuation.resume(returning: callbackURL)
            }

            session.presentationContextProvider = NSApplication.shared.windows.first.flatMap { window in
                AuthPresentationContext(anchor: window)
            }
            session.prefersEphemeralWebBrowserSession = false

            if !session.start() {
                continuation.resume(throwing: GoogleDriveError.authenticationFailed("Failed to start authentication session."))
            }
        }

        guard let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
              let code = components.queryItems?.first(where: { $0.name == "code" })?.value else {
            throw GoogleDriveError.authenticationFailed("No authorization code in callback URL.")
        }

        try await exchangeCodeForTokens(code: code, codeVerifier: codeVerifier)
    }

    func signOut() {
        authManager.clearTokens()
        clipDropFolderId = nil
        uploadProgress = 0.0
    }

    // MARK: - Upload and Share

    /// Uploads a file to Google Drive and returns a public share link.
    func uploadAndShare(fileURL: URL, title: String) async throws -> String {
        guard isAuthenticated || authManager.hasValidCredentials else {
            throw GoogleDriveError.notAuthenticated
        }

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw GoogleDriveError.fileNotFound
        }

        uploadProgress = 0.0

        // Ensure we have the ClipDrop folder
        let folderId = try await getOrCreateClipDropFolder()

        // Perform resumable upload
        let fileId = try await resumableUpload(fileURL: fileURL, title: title, parentFolderId: folderId)

        // Set public read permission
        try await setPublicReadPermission(fileId: fileId)

        // Build the share link
        let shareLink = "https://drive.google.com/file/d/\(fileId)/view?usp=sharing"

        uploadProgress = 1.0

        return shareLink
    }

    // MARK: - Token Exchange

    private func exchangeCodeForTokens(code: String, codeVerifier: String) async throws {
        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Constants.clientId),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: codeVerifier),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "redirect_uri", value: Constants.redirectURI),
        ]

        var request = URLRequest(url: URL(string: Constants.tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = components.query?.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw GoogleDriveError.authenticationFailed("Token exchange failed.")
        }

        struct TokenResponse: Decodable {
            let accessToken: String
            let expiresIn: Int
            let refreshToken: String?
            enum CodingKeys: String, CodingKey {
                case accessToken = "access_token"
                case expiresIn = "expires_in"
                case refreshToken = "refresh_token"
            }
        }

        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)

        authManager.storeTokens(
            accessToken: tokenResponse.accessToken,
            refreshToken: tokenResponse.refreshToken,
            expiresIn: tokenResponse.expiresIn
        )
    }

    // MARK: - Folder Management

    private func getOrCreateClipDropFolder() async throws -> String {
        if let folderId = clipDropFolderId {
            return folderId
        }

        let token = try await authManager.validAccessToken()

        // Search for existing folder
        let query = "name='\(Constants.folderName)' and mimeType='\(Constants.folderMimeType)' and trashed=false"
        var searchComponents = URLComponents(string: Constants.driveFilesEndpoint)!
        searchComponents.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "fields", value: "files(id,name)"),
            URLQueryItem(name: "spaces", value: "drive"),
        ]

        var searchRequest = URLRequest(url: searchComponents.url!)
        searchRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (searchData, _) = try await URLSession.shared.data(for: searchRequest)

        struct FileListResponse: Decodable {
            let files: [DriveFile]
        }
        struct DriveFile: Decodable {
            let id: String
            let name: String
        }

        let fileList = try JSONDecoder().decode(FileListResponse.self, from: searchData)

        if let existingFolder = fileList.files.first {
            clipDropFolderId = existingFolder.id
            return existingFolder.id
        }

        // Create new folder
        let metadata: [String: Any] = [
            "name": Constants.folderName,
            "mimeType": Constants.folderMimeType,
        ]
        let metadataData = try JSONSerialization.data(withJSONObject: metadata)

        var createRequest = URLRequest(url: URL(string: Constants.driveFilesEndpoint)!)
        createRequest.httpMethod = "POST"
        createRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        createRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        createRequest.httpBody = metadataData

        let (createData, createResponse) = try await URLSession.shared.data(for: createRequest)

        guard let httpResponse = createResponse as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw GoogleDriveError.folderCreationFailed
        }

        let createdFolder = try JSONDecoder().decode(DriveFile.self, from: createData)
        clipDropFolderId = createdFolder.id
        return createdFolder.id
    }

    // MARK: - Resumable Upload

    private func resumableUpload(fileURL: URL, title: String, parentFolderId: String) async throws -> String {
        let token = try await authManager.validAccessToken()
        let fileSize = try FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int64 ?? 0

        // Step 1: Initiate resumable upload session
        let metadata: [String: Any] = [
            "name": title,
            "parents": [parentFolderId],
        ]
        let metadataData = try JSONSerialization.data(withJSONObject: metadata)

        var initiateComponents = URLComponents(string: Constants.driveUploadEndpoint)!
        initiateComponents.queryItems = [
            URLQueryItem(name: "uploadType", value: "resumable"),
        ]

        var initiateRequest = URLRequest(url: initiateComponents.url!)
        initiateRequest.httpMethod = "POST"
        initiateRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        initiateRequest.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        initiateRequest.setValue("video/mp4", forHTTPHeaderField: "X-Upload-Content-Type")
        initiateRequest.setValue("\(fileSize)", forHTTPHeaderField: "X-Upload-Content-Length")
        initiateRequest.httpBody = metadataData

        let (_, initiateResponse) = try await URLSession.shared.data(for: initiateRequest)

        guard let httpResponse = initiateResponse as? HTTPURLResponse,
              httpResponse.statusCode == 200,
              let resumableURI = httpResponse.value(forHTTPHeaderField: "Location") else {
            throw GoogleDriveError.uploadFailed("Failed to initiate resumable upload session.")
        }

        // Step 2: Upload file in chunks
        let resumableURL = URL(string: resumableURI)!
        let fileHandle = try FileHandle(forReadingFrom: fileURL)
        defer { try? fileHandle.close() }

        let chunkSize = Constants.resumableUploadChunkSize
        var offset: Int64 = 0

        while offset < fileSize {
            let currentToken = try await authManager.validAccessToken()
            let remainingBytes = fileSize - offset
            let currentChunkSize = min(Int64(chunkSize), remainingBytes)

            fileHandle.seek(toFileOffset: UInt64(offset))
            let chunkData = fileHandle.readData(ofLength: Int(currentChunkSize))

            var chunkRequest = URLRequest(url: resumableURL)
            chunkRequest.httpMethod = "PUT"
            chunkRequest.setValue("Bearer \(currentToken)", forHTTPHeaderField: "Authorization")
            chunkRequest.setValue("video/mp4", forHTTPHeaderField: "Content-Type")
            chunkRequest.setValue(
                "bytes \(offset)-\(offset + currentChunkSize - 1)/\(fileSize)",
                forHTTPHeaderField: "Content-Range"
            )
            chunkRequest.httpBody = chunkData

            let (responseData, chunkResponse) = try await URLSession.shared.data(for: chunkRequest)

            guard let chunkHTTPResponse = chunkResponse as? HTTPURLResponse else {
                throw GoogleDriveError.invalidResponse
            }

            switch chunkHTTPResponse.statusCode {
            case 200, 201:
                // Upload complete
                offset = fileSize
                uploadProgress = 1.0

                struct UploadedFile: Decodable {
                    let id: String
                }
                let uploadedFile = try JSONDecoder().decode(UploadedFile.self, from: responseData)
                return uploadedFile.id

            case 308:
                // Chunk accepted, continue uploading
                offset += currentChunkSize
                uploadProgress = Double(offset) / Double(fileSize)

            case 403:
                throw GoogleDriveError.quotaExceeded

            default:
                throw GoogleDriveError.uploadFailed("Chunk upload returned status \(chunkHTTPResponse.statusCode).")
            }
        }

        throw GoogleDriveError.uploadFailed("Upload completed without receiving a file ID.")
    }

    // MARK: - Permissions

    private func setPublicReadPermission(fileId: String) async throws {
        let token = try await authManager.validAccessToken()

        let permissionURL = URL(string: "\(Constants.driveFilesEndpoint)/\(fileId)/permissions")!
        let permission: [String: String] = [
            "role": "reader",
            "type": "anyone",
        ]

        var request = URLRequest(url: permissionURL)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: permission)

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw GoogleDriveError.permissionSetFailed
        }
    }
}

// MARK: - PKCE Helper

private enum PKCEHelper {
    static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func generateCodeChallenge(from verifier: String) -> String {
        guard let data = verifier.data(using: .ascii) else { return "" }
        var hash = [UInt8](repeating: 0, count: 32)
        data.withUnsafeBytes { buffer in
            _ = CC_SHA256(buffer.baseAddress, CC_LONG(buffer.count), &hash)
        }
        return Data(hash)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

// MARK: - Auth Presentation Context

private final class AuthPresentationContext: NSObject, ASWebAuthenticationPresentationContextProviding {
    let anchor: ASPresentationAnchor

    init(anchor: ASPresentationAnchor) {
        self.anchor = anchor
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchor
    }
}
