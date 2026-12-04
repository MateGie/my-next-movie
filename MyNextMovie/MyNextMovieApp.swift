import SwiftUI

@main
struct MyNextMovieApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

private struct RootView: View {
    var body: some View {
        TabView {
            Tab("Movies", systemImage: symbolNameMovies) { moviesContent }
            Tab("Search", systemImage: symbolNameSearch, role: .search) { searchContent }
        }
    }

    private var moviesContent: some View {
        MovieListView(
            viewModel: MovieListViewModel(loadMovies: fetchPopularMovies),
            loadDetails: fetchMovieDetails
        )
    }

    private var searchContent: some View {
        SearchView(
            viewModel: SearchViewModel(searchMovies: searchTMDBMovies),
            loadDetails: fetchMovieDetails
        )
    }
}
