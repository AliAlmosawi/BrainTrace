//
//  AuthService.swift
//  BrainTrace
//
//  Single place for all Firebase Authentication logic (email + password).
//  Views read `AuthService` from the environment; Firebase itself stores and
//  manages the accounts, and persists the session in the Keychain so users
//  stay signed in across app launches.
//

import Foundation
import Observation
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

/// The bits of the Firebase user the UI needs.
nonisolated struct AuthUser: Equatable, Sendable {
    let uid: String
    let email: String?
}

@Observable
final class AuthService {

    /// The signed-in user, or `nil` when signed out.
    private(set) var user: AuthUser?

    /// `true` until we've read the persisted Firebase session at launch.
    private(set) var isCheckingSession = true

    /// Set right after sign-up so the new user goes through the existing
    /// profile setup screens (Identity → Interests) before reaching Home.
    private(set) var needsOnboarding = false

    /// `true` when the signed-in account is listed in Firestore `admins/{uid}`
    /// (or has the older `admin` custom claim). Admins are only added or removed in the
    /// Firebase console; the security rules stop the app from writing to `admins`.
    private(set) var isAdmin = false

    /// The account whose admin check has finished. Until it matches the signed-in account,
    /// the app waits instead of briefly showing the player tabs to an admin.
    private(set) var roleCheckedUID: String?

    /// `true` once we know whether the signed-in account is an admin.
    var isRoleKnown: Bool { user != nil && roleCheckedUID == user?.uid }

    var isSignedIn: Bool { user != nil }

    @ObservationIgnored private var listenerHandle: AuthStateDidChangeListenerHandle?

    // Note: no Firebase calls in init — this object is created before
    // AppDelegate runs `FirebaseApp.configure()`.
    init() {}

    /// Restores any saved session and starts listening for auth changes.
    /// Call once the app has launched (Firebase is configured by then).
    func start() {
        guard listenerHandle == nil else { return }
        // Xcode previews don't run AppDelegate, so Firebase isn't configured there.
        guard FirebaseApp.app() != nil else {
            isCheckingSession = false
            return
        }

        user = Auth.auth().currentUser.map(AuthUser.init)
        isCheckingSession = false
        Task { await refreshRole() }

        listenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, firebaseUser in
            let newUser = firebaseUser.map(AuthUser.init)
            Task { @MainActor in
                self?.user = newUser
                await self?.refreshRole()
            }
        }
    }

    // MARK: - Sign up / Sign in / Sign out

    func signUp(email: String, password: String) async throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        try validate(email: email, password: password)
        // The app's sign-up screen promises "at least 8 characters".
        guard password.count >= 8 else { throw AuthServiceError.weakPassword }

        // Set before creating the account so Root doesn't jump straight to
        // Home when the auth listener fires.
        needsOnboarding = true
        do {
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            user = AuthUser(result.user)
            await refreshRole()
        } catch {
            needsOnboarding = false
            throw AuthServiceError(error)
        }
    }

    func signIn(email: String, password: String) async throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        try validate(email: email, password: password)
        do {
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            needsOnboarding = false
            user = AuthUser(result.user)
            await refreshRole()
        } catch {
            throw AuthServiceError(error)
        }
    }

    func signOut() throws {
        do {
            try Auth.auth().signOut()
            needsOnboarding = false
            isAdmin = false
            roleCheckedUID = nil
            user = nil
        } catch {
            throw AuthServiceError(error)
        }
    }

    // MARK: - Password reset

    /// Asks Firebase to email a password-reset link. The link opens Firebase's
    /// own web page, where the user picks a new password and then logs in here.
    func sendPasswordReset(email: String) async throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty else { throw AuthServiceError.missingEmail }
        do {
            try await Auth.auth().sendPasswordReset(withEmail: email)
        } catch {
            // Don't reveal whether an account exists for this email:
            // an unknown address gets the same "check your inbox" screen.
            let nsError = error as NSError
            if nsError.domain == AuthErrorDomain,
               AuthErrorCode(rawValue: nsError.code) == .userNotFound {
                return
            }
            throw AuthServiceError(error)
        }
    }

    // MARK: - Change password (signed in)

    /// Changes the password of the signed-in account. Firebase needs a recent
    /// login for this, so the current password is checked first.
    func changePassword(current: String, new newPassword: String) async throws {
        guard let firebaseUser = Auth.auth().currentUser, let email = firebaseUser.email else {
            throw AuthServiceError.other("Log in again to change your password.")
        }
        guard !current.isEmpty else { throw AuthServiceError.missingPassword }
        guard newPassword.count >= 8 else { throw AuthServiceError.weakPassword }
        do {
            let credential = EmailAuthProvider.credential(withEmail: email, password: current)
            try await firebaseUser.reauthenticate(with: credential)
            try await firebaseUser.updatePassword(to: newPassword)
        } catch {
            let mapped = AuthServiceError(error)
            throw mapped == .incorrectCredentials
                ? AuthServiceError.other("Your current password is wrong.") : mapped
        }
    }

    /// Called when the new user finishes (or skips) profile setup.
    func finishOnboarding() {
        needsOnboarding = false
    }

    // MARK: - Helpers

    /// Works out whether this account is an admin: a document `admins/{uid}` made in the
    /// Firebase console, or the older `admin: true` custom claim on the sign-in token.
    private func refreshRole() async {
        guard let current = Auth.auth().currentUser else {
            isAdmin = false
            roleCheckedUID = nil
            return
        }
        let token = try? await current.getIDTokenResult()
        if (token?.claims["admin"] as? Bool) == true {
            guard Auth.auth().currentUser?.uid == current.uid else { return }
            isAdmin = true
            roleCheckedUID = current.uid
            return
        }
        // Read from the server so an admin added or removed in the console counts straight away.
        let listed = try? await Firestore.firestore()
            .collection("admins").document(current.uid)
            .getDocument(source: .server)
        // Ignore the answer if someone else signed in meanwhile.
        guard Auth.auth().currentUser?.uid == current.uid else { return }
        isAdmin = listed?.exists == true
        roleCheckedUID = current.uid
    }

    private func validate(email: String, password: String) throws {
        guard !email.isEmpty else { throw AuthServiceError.missingEmail }
        guard !password.isEmpty else { throw AuthServiceError.missingPassword }
    }
}

private extension AuthUser {
    // nonisolated: also called from Firebase's listener callback.
    nonisolated init(_ user: User) {
        self.init(uid: user.uid, email: user.email)
    }
}

// MARK: - Friendly error messages

enum AuthServiceError: LocalizedError, Equatable {
    case missingEmail
    case missingPassword
    case invalidEmail
    case weakPassword
    case emailAlreadyInUse
    case incorrectCredentials
    case userDisabled
    case tooManyRequests
    case network
    case emailPasswordNotEnabled
    case other(String)

    /// Maps Firebase's error codes to messages a user can act on.
    init(_ error: Error) {
        if let known = error as? AuthServiceError {
            self = known
            return
        }
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain,
              let code = AuthErrorCode(rawValue: nsError.code) else {
            self = .other(error.localizedDescription)
            return
        }
        switch code {
        case .invalidEmail:                 self = .invalidEmail
        case .weakPassword:                 self = .weakPassword
        case .emailAlreadyInUse:            self = .emailAlreadyInUse
        // Newer Firebase projects return `invalidCredential` for both a wrong
        // password and an unknown email (email-enumeration protection).
        case .wrongPassword, .userNotFound, .invalidCredential:
                                            self = .incorrectCredentials
        case .userDisabled:                 self = .userDisabled
        case .tooManyRequests:              self = .tooManyRequests
        case .networkError:                 self = .network
        case .operationNotAllowed:          self = .emailPasswordNotEnabled
        default:                            self = .other(nsError.localizedDescription)
        }
    }

    var errorDescription: String? {
        switch self {
        case .missingEmail:            "Please enter your email."
        case .missingPassword:         "Please enter your password."
        case .invalidEmail:            "That doesn’t look like a valid email address."
        case .weakPassword:            "That password is too weak. Use at least 8 characters."
        case .emailAlreadyInUse:       "An account with this email already exists. Try logging in instead."
        case .incorrectCredentials:    "Incorrect email or password."
        case .userDisabled:            "This account has been disabled."
        case .tooManyRequests:         "Too many attempts. Please wait a moment and try again."
        case .network:                 "Can’t reach the server. Check your connection and try again."
        case .emailPasswordNotEnabled: "Email sign-in isn’t enabled for this app yet."
        case .other(let message):      message
        }
    }
}
