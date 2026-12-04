import SwiftUI

struct SignInView: View {
    @Bindable var viewModel: AccountViewModel

    var body: some View {
        VStack(spacing: spacingExtraLarge) {
            heading
            signInForm
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var heading: some View {
        VStack(spacing: spacingMedium) {
            Image(systemName: symbolNameMovies)
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            Text("My Next Movie")
                .font(.system(.largeTitle, design: .serif, weight: .bold))
            Text("Sign in to keep your saved movies in sync across devices.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var signInForm: some View {
        VStack(spacing: spacingMedium) {
            TextField("Email", text: $viewModel.email)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textFieldStyle(.roundedBorder)
            SecureField("Password", text: $viewModel.password)
                .textContentType(.password)
                .submitLabel(.go)
                .onSubmit { Task { await viewModel.signIn() } }
                .textFieldStyle(.roundedBorder)
            buttons
            feedback
        }
        .frame(maxWidth: 420)
    }

    private var buttons: some View {
        VStack(spacing: spacingSmall) {
            Button("Sign In") {
                Task { await viewModel.signIn() }
            }
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.canSignIn)
            .frame(maxWidth: .infinity)
            Button("Create Account") {
                Task { await viewModel.signUp() }
            }
            .disabled(!viewModel.canSignUp)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var feedback: some View {
        if case .loading = viewModel.state {
            ProgressView()
        } else if case .failed = viewModel.state {
            Text(viewModel.errorMessage)
                .font(.footnote)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if viewModel.isWaitingForEmailConfirmation {
            Text("Check your email and follow the confirmation link before signing in.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(
                "Passwords must be at least \(minimumPasswordLength) characters to create an account."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview {
    SignInView(viewModel: previewAccountViewModel(signedInEmail: ""))
}
