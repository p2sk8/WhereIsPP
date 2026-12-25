import AppKit
import Foundation
import Network
import Observation
import WhereIsPPCore

struct InMyLifeOAuthSession: Codable, Sendable {
    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date
    var clientId: String
    var tokenEndpoint: String
    var mcpEndpoint: String
}

@MainActor
@Observable
final class InMyLifeStore {
    private static let urlDefaultsKey = "com.personal.whereispp.inmylife.url.v1"
    private static let hostDefaultsKey = "com.personal.whereispp.inmylife.host.v1"
    private static let secretID = SecretID(service: "com.personal.whereispp.inmylife.v1", account: "oauth-session")

    var baseURLString: String {
        didSet {
            UserDefaults.standard.set(baseURLString, forKey: Self.urlDefaultsKey)
        }
    }

    var isConnecting: Bool = false
    var statusMessage: String?
    var isErrorStatus: Bool = false
    /// Whether a login is saved. nil until the keychain has answered.
    private(set) var isConnected: Bool?
    private(set) var connectedEndpointHost: String?

    @ObservationIgnored private let vault: SecretVault
    @ObservationIgnored private var credentialsTask: Task<(endpoint: URL, accessToken: String), Error>?
    @ObservationIgnored private var activeLoopback: OAuthLoopbackServer?
    @ObservationIgnored private var connectTask: Task<Void, Never>?

    init(vault: SecretVault = .app) {
        self.vault = vault
        self.baseURLString = UserDefaults.standard.string(forKey: Self.urlDefaultsKey) ?? ""
        self.connectedEndpointHost = UserDefaults.standard.string(forKey: Self.hostDefaultsKey)
        // Looks only whether a login exists, so macOS does not ask the user for anything.
        Task { isConnected = try? await vault.exists(Self.secretID) }
    }

    /// Reads the login. macOS may ask the user for permission here.
    private func loadSession() async throws -> InMyLifeOAuthSession? {
        guard let data = try await vault.read(Self.secretID),
              let session = try? JSONDecoder().decode(InMyLifeOAuthSession.self, from: data) else {
            return nil
        }
        didUse(session)
        return session
    }

    private func saveSession(_ session: InMyLifeOAuthSession, keepIfFailed: Bool = false) async throws {
        let data = try JSONEncoder().encode(session)
        try await vault.write(data, for: Self.secretID, keepIfFailed: keepIfFailed)
        didUse(session)
    }

    private func didUse(_ session: InMyLifeOAuthSession) {
        isConnected = true
        connectedEndpointHost = URL(string: session.mcpEndpoint)?.host
        UserDefaults.standard.set(connectedEndpointHost, forKey: Self.hostDefaultsKey)
    }

    func allowAskingAgain() {
        vault.allowAskingAgain(Self.secretID)
    }

    func disconnect() {
        cancelConnect()
        Task {
            do {
                try await vault.delete(Self.secretID)
                isConnected = false
                connectedEndpointHost = nil
                UserDefaults.standard.removeObject(forKey: Self.hostDefaultsKey)
                statusMessage = "Disconnected from In My Life."
                isErrorStatus = false
            } catch {
                statusMessage = error.localizedDescription
                isErrorStatus = true
            }
        }
    }

    func cancelConnect() {
        connectTask?.cancel()
        connectTask = nil
        activeLoopback?.stop()
        activeLoopback = nil
        isConnecting = false
    }

    /// Returns a valid (auto-refreshed if needed) MCP endpoint and access token.
    /// Calls made at the same time share one answer, so a login is never refreshed twice at once.
    func validCredentials() async throws -> (endpoint: URL, accessToken: String) {
        if let running = credentialsTask { return try await running.value }
        let task = Task {
            defer { credentialsTask = nil }
            return try await loadCredentials()
        }
        credentialsTask = task
        return try await task.value
    }

    private func loadCredentials() async throws -> (endpoint: URL, accessToken: String) {
        guard var session = try await loadSession() else {
            throw InMyLifeError.notConnected
        }
        guard let mcpURL = URL(string: session.mcpEndpoint) else {
            throw InMyLifeError.invalidURL
        }

        // Refresh proactively if within 60 seconds of expiry
        if session.expiresAt.timeIntervalSinceNow <= 60 {
            guard let refreshToken = session.refreshToken,
                  let tokenURL = URL(string: session.tokenEndpoint) else {
                throw InMyLifeError.unauthorized
            }
            let refreshed = try await refreshAccessToken(
                tokenEndpoint: tokenURL,
                clientId: session.clientId,
                refreshToken: refreshToken
            )
            session.accessToken = refreshed.accessToken
            if let nextRefresh = refreshed.refreshToken {
                session.refreshToken = nextRefresh
            }
            session.expiresAt = Date().addingTimeInterval(TimeInterval(refreshed.expiresIn ?? 3600))
            // The old refresh token may no longer work, so the new login is used even if saving fails.
            try? await saveSession(session, keepIfFailed: true)
        }

        return (mcpURL, session.accessToken)
    }

    // MARK: - Interactive OAuth 2.1 + PKCE Flow

    func startConnect() {
        cancelConnect()

        guard let mcpURL = InMyLifeURLHelper.mcpEndpoint(from: baseURLString) else {
            statusMessage = "Enter a valid In My Life URL (e.g. https://your-app.workers.dev)."
            isErrorStatus = true
            return
        }

        isConnecting = true
        statusMessage = "Discovering OAuth endpoints…"
        isErrorStatus = false

        connectTask = Task { [weak self] in
            guard let self else { return }
            do {
                let session = try await self.runOAuthFlow(mcpURL: mcpURL)
                try await self.saveSession(session)
                self.isConnecting = false
                self.statusMessage = "Connected to \(mcpURL.host ?? mcpURL.absoluteString)."
                self.isErrorStatus = false
            } catch is CancellationError {
                self.isConnecting = false
                self.statusMessage = "Sign-in cancelled."
                self.isErrorStatus = false
            } catch {
                self.isConnecting = false
                self.statusMessage = error.localizedDescription
                self.isErrorStatus = true
            }
            self.activeLoopback?.stop()
            self.activeLoopback = nil
        }
    }

    private func runOAuthFlow(mcpURL: URL) async throws -> InMyLifeOAuthSession {
        // 1. Discover authorization server via RFC 9728 protected resource metadata
        let authServerBase = try await discoverAuthorizationServer(for: mcpURL)

        // 2. Discover authorization, token, and dynamic registration endpoints (RFC 8414)
        let metadata = try await fetchAuthServerMetadata(authServerBase: authServerBase)

        // 3. Start local loopback HTTP callback listener on 127.0.0.1:<ephemeral>
        let loopback = OAuthLoopbackServer()
        self.activeLoopback = loopback
        let port = try await loopback.start()
        let redirectURI = "http://127.0.0.1:\(port)/callback"

        // 4. Dynamic client registration (RFC 7591)
        statusMessage = "Registering WhereIsPP with OAuth server…"
        let clientId = try await registerClient(
            registrationEndpoint: metadata.registrationEndpoint,
            redirectURI: redirectURI
        )

        // 5. Build PKCE authorization URL and open in default browser
        let pkce = PKCEPair.generate()
        let state = PKCEPair.generate().verifier

        guard var authComponents = URLComponents(url: metadata.authorizationEndpoint, resolvingAgainstBaseURL: false) else {
            throw InMyLifeError.invalidURL
        }
        authComponents.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "scope", value: "email"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]
        guard let authURL = authComponents.url else {
            throw InMyLifeError.invalidURL
        }

        statusMessage = "Approve access in your browser…"
        NSWorkspace.shared.open(authURL)

        // 6. Wait for loopback callback with authorization code
        let callback = try await loopback.waitForCallback()
        if let errDesc = callback.errorDescription {
            throw InMyLifeError.toolError("Sign-in denied: \(errDesc)")
        }
        guard callback.state == state, let code = callback.code, !code.isEmpty else {
            throw InMyLifeError.protocolError("Invalid OAuth callback state or missing code.")
        }

        // 7. Exchange code + PKCE verifier for tokens
        statusMessage = "Exchanging token…"
        let tokenResponse = try await exchangeCode(
            tokenEndpoint: metadata.tokenEndpoint,
            clientId: clientId,
            code: code,
            redirectURI: redirectURI,
            codeVerifier: pkce.verifier
        )

        return InMyLifeOAuthSession(
            accessToken: tokenResponse.accessToken,
            refreshToken: tokenResponse.refreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn ?? 3600)),
            clientId: clientId,
            tokenEndpoint: metadata.tokenEndpoint.absoluteString,
            mcpEndpoint: mcpURL.absoluteString
        )
    }

    // MARK: - OAuth HTTP Helpers

    private struct ProtectedResourceMetadata: Decodable {
        let authorizationServers: [String]
        enum CodingKeys: String, CodingKey {
            case authorizationServers = "authorization_servers"
        }
    }

    private struct AuthServerMetadata {
        let authorizationEndpoint: URL
        let tokenEndpoint: URL
        let registrationEndpoint: URL
    }

    private struct RawAuthServerMetadata: Decodable {
        let authorizationEndpoint: String
        let tokenEndpoint: String
        let registrationEndpoint: String?
        enum CodingKeys: String, CodingKey {
            case authorizationEndpoint = "authorization_endpoint"
            case tokenEndpoint = "token_endpoint"
            case registrationEndpoint = "registration_endpoint"
        }
    }

    private struct ClientRegistrationResponse: Decodable {
        let clientId: String
        enum CodingKeys: String, CodingKey {
            case clientId = "client_id"
        }
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String?
        let expiresIn: Int?
        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
        }
    }

    private func discoverAuthorizationServer(for mcpURL: URL) async throws -> URL {
        var candidates: [URL] = []
        if let specific = InMyLifeURLHelper.resourceMetadataURL(for: mcpURL) {
            candidates.append(specific)
        }
        if var root = URLComponents(url: mcpURL, resolvingAgainstBaseURL: false) {
            root.path = "/.well-known/oauth-protected-resource"
            root.query = nil
            if let url = root.url { candidates.append(url) }
        }

        for url in candidates {
            if let (data, response) = try? await URLSession.shared.data(from: url),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let meta = try? JSONDecoder().decode(ProtectedResourceMetadata.self, from: data),
               let first = meta.authorizationServers.first,
               let serverURL = URL(string: first) {
                return serverURL
            }
        }

        throw InMyLifeError.protocolError("Could not discover OAuth metadata at \(mcpURL.host ?? mcpURL.absoluteString).")
    }

    private func fetchAuthServerMetadata(authServerBase: URL) async throws -> AuthServerMetadata {
        let baseStr = authServerBase.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let candidates = [
            URL(string: "\(baseStr)/.well-known/oauth-authorization-server"),
            URL(string: "\(baseStr)/.well-known/openid-configuration")
        ].compactMap { $0 }

        for url in candidates {
            if let (data, response) = try? await URLSession.shared.data(from: url),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let raw = try? JSONDecoder().decode(RawAuthServerMetadata.self, from: data),
               let authEndpoint = URL(string: raw.authorizationEndpoint),
               let tokenEndpoint = URL(string: raw.tokenEndpoint),
               let regStr = raw.registrationEndpoint,
               let regEndpoint = URL(string: regStr) {
                return AuthServerMetadata(
                    authorizationEndpoint: authEndpoint,
                    tokenEndpoint: tokenEndpoint,
                    registrationEndpoint: regEndpoint
                )
            }
        }

        throw InMyLifeError.protocolError("OAuth server metadata is missing required endpoints.")
    }

    private func registerClient(registrationEndpoint: URL, redirectURI: String) async throws -> String {
        var request = URLRequest(url: registrationEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "client_name": "WhereIsPP",
            "redirect_uris": [redirectURI],
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
            "token_endpoint_auth_method": "none"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Client registration failed"
            throw InMyLifeError.protocolError(String(msg.prefix(200)))
        }
        let decoded = try JSONDecoder().decode(ClientRegistrationResponse.self, from: data)
        return decoded.clientId
    }

    private func exchangeCode(
        tokenEndpoint: URL,
        clientId: String,
        code: String,
        redirectURI: String,
        codeVerifier: String
    ) async throws -> TokenResponse {
        try await postForm(tokenEndpoint: tokenEndpoint, params: [
            "grant_type": "authorization_code",
            "client_id": clientId,
            "code": code,
            "redirect_uri": redirectURI,
            "code_verifier": codeVerifier
        ])
    }

    private func refreshAccessToken(
        tokenEndpoint: URL,
        clientId: String,
        refreshToken: String
    ) async throws -> TokenResponse {
        try await postForm(tokenEndpoint: tokenEndpoint, params: [
            "grant_type": "refresh_token",
            "client_id": clientId,
            "refresh_token": refreshToken
        ])
    }

    private func postForm(tokenEndpoint: URL, params: [String: String]) async throws -> TokenResponse {
        var request = URLRequest(url: tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=")
        let encoded = params.map { key, value in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }.joined(separator: "&")
        request.httpBody = Data(encoded.utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw InMyLifeError.protocolError("Non-HTTP token response.")
        }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 400 || http.statusCode == 401 {
                throw InMyLifeError.unauthorized
            }
            let msg = String(data: data, encoding: .utf8) ?? "Token exchange failed"
            throw InMyLifeError.httpError(statusCode: http.statusCode, message: String(msg.prefix(200)))
        }
        return try JSONDecoder().decode(TokenResponse.self, from: data)
    }
}

// MARK: - Minimal Loopback HTTP Listener for OAuth Callback

private struct OAuthCallbackResult: Sendable {
    let code: String?
    let state: String?
    let errorDescription: String?
}

private final class OAuthLoopbackServer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.personal.whereispp.oauth-loopback")
    private var listener: NWListener?
    private var startContinuation: CheckedContinuation<UInt16, Error>?
    private var callbackContinuation: CheckedContinuation<OAuthCallbackResult, Error>?
    private var bufferedResult: OAuthCallbackResult?
    private var isStopped = false

    func start() async throws -> UInt16 {
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: .any)

        let listener = try NWListener(using: params)
        self.listener = listener

        return try await withCheckedThrowingContinuation { continuation in
            self.startContinuation = continuation

            listener.stateUpdateHandler = { [weak self] state in
                guard let self, let cont = self.startContinuation else { return }
                switch state {
                case .ready:
                    if let port = listener.port?.rawValue {
                        self.startContinuation = nil
                        cont.resume(returning: port)
                    }
                case .failed(let err):
                    self.startContinuation = nil
                    cont.resume(throwing: err)
                default:
                    break
                }
            }

            listener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection: connection)
            }

            listener.start(queue: queue)
        }
    }

    func waitForCallback() async throws -> OAuthCallbackResult {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [weak self] in
                guard let self else {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                if let buffered = self.bufferedResult {
                    self.bufferedResult = nil
                    continuation.resume(returning: buffered)
                } else if self.isStopped {
                    continuation.resume(throwing: CancellationError())
                } else {
                    self.callbackContinuation = continuation
                }
            }
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.isStopped = true
            self.listener?.cancel()
            self.listener = nil
            if let cont = self.callbackContinuation {
                self.callbackContinuation = nil
                cont.resume(throwing: CancellationError())
            }
        }
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self else {
                connection.cancel()
                return
            }

            let rawRequest = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let firstLine = rawRequest.components(separatedBy: "\r\n").first ?? ""
            let parts = firstLine.split(separator: " ")
            let targetPath = parts.count >= 2 ? String(parts[1]) : "/"

            let components = URLComponents(string: "http://127.0.0.1\(targetPath)")
            let queryItems = components?.queryItems ?? []
            let code = queryItems.first(where: { $0.name == "code" })?.value
            let state = queryItems.first(where: { $0.name == "state" })?.value
            let err = queryItems.first(where: { $0.name == "error_description" })?.value
                ?? queryItems.first(where: { $0.name == "error" })?.value

            let succeeded = (code != nil && err == nil)
            let html = succeeded
                ? "<!doctype html><html><body style='font-family:-apple-system,sans-serif;text-align:center;padding:48px'><h2>Connected to WhereIsPP</h2><p>You can close this tab and return to WhereIsPP.</p></body></html>"
                : "<!doctype html><html><body style='font-family:-apple-system,sans-serif;text-align:center;padding:48px'><h2>Sign-in did not complete</h2><p>You can close this tab.</p></body></html>"

            let response = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(html.utf8.count)\r\nConnection: close\r\n\r\n\(html)"
            connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })

            guard targetPath.hasPrefix("/callback") else { return }

            let result = OAuthCallbackResult(code: code, state: state, errorDescription: err)
            if let cont = self.callbackContinuation {
                self.callbackContinuation = nil
                cont.resume(returning: result)
            } else {
                self.bufferedResult = result
            }
        }
    }
}
