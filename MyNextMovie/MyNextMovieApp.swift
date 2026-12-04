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
        AppTabs(
            accountViewModel: makeAccountViewModel(),
            loadPopularMovies: loadPopularMoviesWithCache,
            loadDetails: loadDetailsWithCache
        )
    }

    private func makeAccountViewModel() -> AccountViewModel {
        let viewModel = AccountViewModel(
            account: supabaseAccountService,
            syncSavedMovies: syncAccountMovies,
            clearSavedMovies: clearLocalSavedMovies
        )
        #if DEBUG
            viewModel.email = testAccountEmail
            viewModel.password = testAccountPassword
        #endif
        return viewModel
    }

    private func loadPopularMoviesWithCache() async throws -> [Movie] {
        try await loadPopularMovies(cache: modelContext)
    }

    private func loadDetailsWithCache(movieId: Int) async throws -> MovieDetails {
        try await loadTMDBMovieDetails(movieId: movieId, cache: modelContext)
    }

    private func syncAccountMovies() async throws {
        try await syncSavedMovies(modelContext, cloud: supabaseSavedMoviesCloud)
    }

    private func clearLocalSavedMovies() {
        clearSavedMovies(modelContext)
    }
}

private struct AppTabs: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query(filter: #Predicate<SavedMovie> { $0.isInCloud == false })
    private var localSavedMovies: [SavedMovie]
    @Query private var removalMarks: [RemovedSavedMovie]
    @State private var accountViewModel: AccountViewModel

    let loadPopularMovies: MovieLoader
    let loadDetails: MovieDetailsLoader

    init(
        accountViewModel: AccountViewModel,
        loadPopularMovies: @escaping MovieLoader,
        loadDetails: @escaping MovieDetailsLoader
    ) {
        _accountViewModel = State(initialValue: accountViewModel)
        self.loadPopularMovies = loadPopularMovies
        self.loadDetails = loadDetails
    }

    var body: some View {
        content
            .task { await accountViewModel.syncSavedMovies() }
            .onChange(of: scenePhase, handleScenePhaseChange)
            .onChange(of: unsyncedChangeCount, handleUnsyncedChange)
    }

    @ViewBuilder
    private var content: some View {
        if accountViewModel.isSignedIn {
            tabs
        } else {
            SignInView(viewModel: accountViewModel)
        }
    }

    private var tabs: some View {
        TabView {
            Tab("Movies", systemImage: symbolNameMovies) { moviesContent }
            Tab("Saved", systemImage: symbolNameSaved) { savedContent }
            Tab("Cinemas", systemImage: symbolNameCinema) { cinemaMap }
            Tab("Account", systemImage: symbolNameAccount) {
                AccountView(viewModel: accountViewModel)
            }
            Tab("Search", systemImage: symbolNameSearch, role: .search) { searchContent }
        }
    }

    private var unsyncedChangeCount: Int {
        localSavedMovies.count + removalMarks.count
    }

    private var moviesContent: some View {
        MovieListView(
            viewModel: MovieListViewModel(loadMovies: loadPopularMovies),
            loadDetails: loadDetails
        )
    }

    private var savedContent: some View {
        SavedMoviesView(loadDetails: loadDetails)
    }

    private var cinemaMap: some View {
        let viewModel = CinemaMapViewModel(
            cinemas: wroclawCinemas,
            findUserLocation: findUserLocation,
            lastKnownLocation: lastKnownUserLocation
        )
        return CinemaMapView(viewModel: viewModel, findRoute: findMapKitRoute, placement: .tab)
    }

    private var searchContent: some View {
        let viewModel = SearchViewModel(searchMovies: searchTMDBMovies)
        let wishViewModel = WishSearchViewModel(
            parseWish: parseWishWithAI,
            searchByFilters: searchTMDBMoviesByFilters,
            searchByText: searchTMDBMovies
        )
        return SearchView(
            viewModel: viewModel,
            wishViewModel: wishViewModel,
            loadDetails: loadDetails
        )
    }

    private func handleScenePhaseChange(_ oldPhase: ScenePhase, _ newPhase: ScenePhase) {
        if newPhase == .active {
            Task { await accountViewModel.syncSavedMovies() }
        }
    }

    private func handleUnsyncedChange(_ oldCount: Int, _ newCount: Int) {
        if newCount > oldCount {
            Task { await accountViewModel.syncSavedMovies() }
        }
    }
}
