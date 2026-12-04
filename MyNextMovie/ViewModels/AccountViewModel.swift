import Foundation
import Observation

@Observable
final class AccountViewModel {
    var email = ""
    var password = ""

    private(set) var signedInEmail: String
    private(set) var state: LoadState = .idle
    private(set) var errorMessage = ""
    private(set) var isWaitingForEmailConfirmation = false
    private(set) var syncState: LoadState = .idle
    private(set) var syncErrorMessage = ""

    private let account: AccountService
    private let syncRequest: () async throws -> Void
    private let clearSavedMovies: @MainActor () -> Void
    private var isSyncing = false
    private var syncRequestedAgain = false

    init(
        account: AccountService,
        syncSavedMovies: @escaping () async throws -> Void,
        clearSavedMovies: @escaping @MainActor () -> Void
    ) {
        self.account = account
        self.syncRequest = syncSavedMovies
        self.clearSavedMovies = clearSavedMovies
        self.signedInEmail = account.signedInEmail()
    }

    var isSignedIn: Bool {
        !signedInEmail.isEmpty
    }

    var canSignIn: Bool {
        canSubmit && !password.isEmpty
    }

    var canSignUp: Bool {
        canSignIn && password.count >= minimumPasswordLength
    }

    func signIn() async {
        await submit(account.signIn)
    }

    func signUp() async {
        guard canSignUp else { return }
        await submit(account.signUp)
    }

    func syncSavedMovies() async {
        guard isSignedIn else { return }
        if isSyncing {
            syncRequestedAgain = true
            return
        }

        isSyncing = true
        repeat {
            syncRequestedAgain = false
            syncState = .loading
            syncErrorMessage = ""
            do {
                try await syncRequest()
                syncState = .loaded
            } catch {
                syncState = .failed
                syncErrorMessage = error.localizedDescription
            }
        } while syncRequestedAgain && isSignedIn
        isSyncing = false
    }

    func signOut() async {
        await syncSavedMovies()
        try? await account.signOut()
        signedInEmail = ""
        clearSavedMovies()
    }

    private var canSubmit: Bool {
        !email.trimmingCharacters(in: .whitespaces).isEmpty && !isLoading
    }

    private var isLoading: Bool {
        if case .loading = state {
            return true
        }
        return false
    }

    private func submit(_ request: AccountRequest) async {
        guard canSignIn else { return }
        state = .loading
        errorMessage = ""
        isWaitingForEmailConfirmation = false

        do {
            let result = try await request(
                email.trimmingCharacters(in: .whitespaces),
                password
            )
            password = ""
            if result.isEmpty {
                isWaitingForEmailConfirmation = true
            } else {
                signedInEmail = result
                await syncSavedMovies()
            }
            state = .loaded
        } catch {
            state = .failed
            errorMessage = error.localizedDescription
        }
    }
}
