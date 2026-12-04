import SwiftUI

struct AccountView: View {
    let viewModel: AccountViewModel

    var body: some View {
        NavigationStack { accountForm }
    }

    private var accountForm: some View {
        Form {
            signedInSection
            syncSection
            signOutSection
        }
        .navigationTitle("Account")
    }

    private var signedInSection: some View {
        Section("Signed in as") { Text(viewModel.signedInEmail) }
    }

    private var syncSection: some View {
        Section("Saved movies") { syncStatus }
    }

    private var signOutSection: some View {
        Section {
            signOutButton
            signOutMessage
        }
    }

    private var signOutButton: some View {
        Button("Sign Out", role: .destructive, action: signOut)
    }

    private var signOutMessage: some View {
        Text("Your saved movies stay in your account and are removed from this device.")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var syncStatus: some View {
        switch viewModel.syncState {
        case .idle:
            Label("Not synced yet", systemImage: symbolNameSyncIdle)
        case .loading:
            Label("Syncing with your account", systemImage: symbolNameSyncLoading)
        case .loaded:
            Label("In sync with your account", systemImage: symbolNameSyncLoaded)
        case .failed:
            failedSyncStatus
        }
    }

    private var failedSyncStatus: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text(viewModel.syncErrorMessage)
                .foregroundStyle(.red)
            Button("Try again", action: retrySync)
        }
    }

    private func signOut() {
        Task { await viewModel.signOut() }
    }

    private func retrySync() {
        Task { await viewModel.syncSavedMovies() }
    }
}

func previewAccountViewModel(signedInEmail: String) -> AccountViewModel {
    let account = AccountService(
        signedInEmail: { signedInEmail },
        signIn: { email, _ in email },
        signUp: { email, _ in email },
        signOut: {}
    )
    return AccountViewModel(
        account: account,
        syncSavedMovies: {},
        clearSavedMovies: {}
    )
}

#Preview {
    AccountView(viewModel: previewAccountViewModel(signedInEmail: "test@example.com"))
}
