import SwiftUI

struct PopularMoviesPreview<Content: View>: View {
    @ViewBuilder let content: ([Movie]) -> Content

    @State private var movies: [Movie] = []
    @State private var errorMessage = ""

    var body: some View {
        Group { stateContent }
            .task { await load() }
    }

    @ViewBuilder
    private var stateContent: some View {
        if !movies.isEmpty {
            content(movies)
        } else if !errorMessage.isEmpty {
            Text(errorMessage)
                .foregroundStyle(.secondary)
                .padding()
        } else {
            ProgressView()
        }
    }

    private func load() async {
        do {
            movies = try await fetchPopularMovies()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
