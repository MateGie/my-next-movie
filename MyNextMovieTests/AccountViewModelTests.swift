import Foundation
import Testing

@testable import MyNextMovie

@MainActor
struct AccountViewModelTests {
    @Test func startsSignedOut() {
        let viewModel = makeViewModel(TestAccount())

        #expect(!viewModel.isSignedIn)
        #expect(viewModel.signedInEmail.isEmpty)
    }

    @Test func newAccountNeedsLongEnoughPassword() {
        let viewModel = makeViewModel(TestAccount())
        viewModel.email = "person@example.com"
        viewModel.password = "12345"

        #expect(viewModel.canSignIn)
        #expect(!viewModel.canSignUp)

        viewModel.password = "123456"
        #expect(viewModel.canSignUp)
    }

    @Test func signInTrimsEmailClearsPasswordAndSyncs() async {
        let account = TestAccount()
        let viewModel = makeViewModel(account)
        viewModel.email = "  person@example.com  "
        viewModel.password = "secret"

        await viewModel.signIn()

        #expect(viewModel.signedInEmail == "person@example.com")
        #expect(viewModel.password.isEmpty)
        #expect(account.syncCount == 1)
        #expect(isLoaded(viewModel.state))
    }

    @Test func showsErrorWhenSignInFails() async {
        let account = TestAccount()
        account.isOffline = true
        let viewModel = makeViewModel(account)
        viewModel.email = "person@example.com"
        viewModel.password = "secret"

        await viewModel.signIn()

        #expect(isFailed(viewModel.state))
        #expect(!viewModel.errorMessage.isEmpty)
        #expect(!viewModel.isSignedIn)
    }

    @Test func signUpSignsInWhenNoConfirmationIsNeeded() async {
        let viewModel = makeViewModel(TestAccount())
        viewModel.email = "person@example.com"
        viewModel.password = "long enough"

        await viewModel.signUp()

        #expect(viewModel.signedInEmail == "person@example.com")
        #expect(!viewModel.isWaitingForEmailConfirmation)
    }

    @Test func signUpWaitsForEmailConfirmation() async {
        let account = TestAccount()
        account.requiresEmailConfirmation = true
        let viewModel = makeViewModel(account)
        viewModel.email = "person@example.com"
        viewModel.password = "long enough"

        await viewModel.signUp()

        #expect(viewModel.isWaitingForEmailConfirmation)
        #expect(!viewModel.isSignedIn)
    }

    @Test func userFromLastTimeIsSignedInAtOnce() {
        let account = TestAccount()
        account.signedInEmail = "returning@example.com"

        let viewModel = makeViewModel(account)

        #expect(viewModel.isSignedIn)
        #expect(viewModel.signedInEmail == account.signedInEmail)
    }

    @Test func doesNotSyncWhenSignedOut() async {
        let account = TestAccount()
        let viewModel = makeViewModel(account)

        await viewModel.syncSavedMovies()

        #expect(account.syncCount == 0)
    }

    @Test func showsErrorWhenSyncFails() async {
        let account = TestAccount()
        account.signedInEmail = "person@example.com"
        account.isOffline = true
        let viewModel = makeViewModel(account)

        await viewModel.syncSavedMovies()

        #expect(isFailed(viewModel.syncState))
        #expect(!viewModel.syncErrorMessage.isEmpty)
    }

    @Test func syncWorksAgainAfterFailure() async {
        let account = TestAccount()
        account.signedInEmail = "person@example.com"
        account.syncFailuresRemaining = 1
        let viewModel = makeViewModel(account)

        await viewModel.syncSavedMovies()
        #expect(isFailed(viewModel.syncState))

        await viewModel.syncSavedMovies()
        #expect(isLoaded(viewModel.syncState))
        #expect(account.syncCount == 2)
    }

    @Test func signOutSyncsThenClearsDevice() async {
        let account = TestAccount()
        account.signedInEmail = "person@example.com"
        let viewModel = makeViewModel(account)

        await viewModel.signOut()

        #expect(account.events == ["sync", "signOut", "clear"])
        #expect(!viewModel.isSignedIn)
        #expect(account.clearCount == 1)
    }
}

@MainActor
private final class TestAccount {
    var signedInEmail = ""
    var isOffline = false
    var requiresEmailConfirmation = false
    var syncFailuresRemaining = 0
    var syncCount = 0
    var clearCount = 0
    var events: [String] = []

    func service() -> AccountService {
        AccountService(
            signedInEmail: { self.signedInEmail },
            signIn: signIn,
            signUp: signUp,
            signOut: signOut
        )
    }

    private func signIn(email: String, password: String) async throws -> String {
        guard !isOffline else { throw NoConnection() }
        signedInEmail = email
        return email
    }

    private func signUp(email: String, password: String) async throws -> String {
        guard !isOffline else { throw NoConnection() }
        if requiresEmailConfirmation {
            return ""
        }
        signedInEmail = email
        return email
    }

    private func signOut() {
        events.append("signOut")
        signedInEmail = ""
    }

    func sync() async throws {
        events.append("sync")
        syncCount += 1
        if isOffline || syncFailuresRemaining > 0 {
            syncFailuresRemaining = max(0, syncFailuresRemaining - 1)
            throw NoConnection()
        }
    }

    func clear() {
        events.append("clear")
        clearCount += 1
    }
}

@MainActor
private func makeViewModel(_ account: TestAccount) -> AccountViewModel {
    AccountViewModel(
        account: account.service(),
        syncSavedMovies: { try await account.sync() },
        clearSavedMovies: { account.clear() }
    )
}

private func isLoaded(_ state: LoadState) -> Bool {
    if case .loaded = state {
        return true
    }
    return false
}

private func isFailed(_ state: LoadState) -> Bool {
    if case .failed = state {
        return true
    }
    return false
}
