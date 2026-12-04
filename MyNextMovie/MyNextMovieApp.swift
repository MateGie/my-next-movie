import SwiftData
import SwiftUI

@main
struct MyNextMovieApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: storedModelTypes)
    }
}

private struct RootView: View {
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        TabView {
            Tab("Movies", systemImage: symbolNameMovies) { moviesContent }
            Tab("Saved", systemImage: symbolNameSaved) { savedContent }
            Tab("Search", systemImage: symbolNameSearch, role: .search) { searchContent }
        }
    }

    private var moviesContent: some View {
        MovieListView(
            viewModel: MovieListViewModel(loadMovies: loadPopularMoviesWithCache),
            loadDetails: loadDetailsWithCache
        )
    }

    private var savedContent: some View {
        SavedMoviesView(loadDetails: loadDetailsWithCache)
    }

    private var searchContent: some View {
        SearchView(
            viewModel: SearchViewModel(searchMovies: searchTMDBMovies),
            loadDetails: loadDetailsWithCache
        )
    }

    private func loadPopularMoviesWithCache() async throws -> [Movie] {
        try await loadPopularMovies(cache: modelContext)
    }

    private func loadDetailsWithCache(movieId: Int) async throws -> MovieDetails {
        try await loadTMDBMovieDetails(movieId: movieId, cache: modelContext)
    }
}
