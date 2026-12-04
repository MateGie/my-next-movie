import SwiftData
import SwiftUI

/// How long to wait after the last keystroke before searching.
private let searchDelayAfterTyping = Duration.milliseconds(300)

private let searchInputKeySeparator = "|"
private let maxWishLength = 200

struct SearchView: View {
    @State private var viewModel: SearchViewModel
    @State private var wishViewModel: WishSearchViewModel
    @State private var isShowingAIResults = false
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SearchHistoryEntry.searchedAt, order: .reverse)
    private var searchHistoryEntries: [SearchHistoryEntry]
    let loadDetails: MovieDetailsLoader

    init(
        viewModel: SearchViewModel,
        wishViewModel: WishSearchViewModel,
        loadDetails: @escaping MovieDetailsLoader
    ) {
        _viewModel = State(initialValue: viewModel)
        _wishViewModel = State(initialValue: wishViewModel)
        self.loadDetails = loadDetails
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                genreFilter
                aiSearchControl
                content.frame(maxHeight: .infinity)
            }
            .navigationTitle("Search")
            .searchable(text: $viewModel.query, prompt: "Title or keyword")
            .onSubmit(of: .search, askAI)
            .onChange(of: viewModel.query) { _, _ in isShowingAIResults = false }
            .onChange(of: viewModel.selectedGenreId) { _, _ in isShowingAIResults = false }
            .navigationDestination(for: Movie.self) { movie in
                MovieDetailView(movie: movie, loadDetails: loadDetails)
            }
            .task(id: searchInputKey(viewModel.query, viewModel.selectedGenreId)) {
                await searchAfterPause()
            }
        }
    }

    private var genreFilter: some View {
        GenreFilter(selectedGenreId: viewModel.selectedGenreId, toggleGenre: viewModel.toggleGenre)
    }

    @ViewBuilder
    private var aiSearchControl: some View {
        if isShowingAIResults {
            aiSummaryBar
        } else if !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            askAIButton
        }
    }

    @ViewBuilder
    private var aiSummaryBar: some View {
        let summary =
            wishViewModel.isPlainSearch
            ? wishViewModel.plainSearchReason
            : filtersSummary(wishViewModel.filters)
        if !summary.isEmpty {
            Text(summary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, spacingSmall)
        }
    }

    private var askAIButton: some View {
        Button(action: askAI) {
            Label("Ask AI", systemImage: symbolNameWish)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal)
        .padding(.vertical, spacingSmall)
    }

    @ViewBuilder
    private var content: some View {
        if isShowingAIResults {
            wishContent
        } else {
            searchContent
        }
    }

    @ViewBuilder
    private var searchContent: some View {
        switch viewModel.state {
        case .idle:
            SearchStartView(
                searches: Array(searchHistoryEntries.prefix(maxSearchHistoryCount)),
                selectQuery: selectQuery,
                clearHistory: { clearSearchHistory(modelContext) }
            )
        case .loading:
            ProgressView()
        case .loaded:
            SearchResults(movies: viewModel.movies, query: viewModel.query)
        case .failed:
            ErrorView(title: "Search failed", message: viewModel.errorMessage) {
                Task { await viewModel.search() }
            }
        }
    }

    @ViewBuilder
    private var wishContent: some View {
        switch wishViewModel.state {
        case .idle, .loading:
            ProgressView()
        case .loaded:
            SearchResults(movies: wishViewModel.movies, query: wishViewModel.wish)
        case .failed:
            ErrorView(title: "Search failed", message: wishViewModel.errorMessage) {
                Task { await wishViewModel.search() }
            }
        }
    }

    private func askAI() {
        let query = viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        let wish = String(String.UnicodeScalarView(query.unicodeScalars.prefix(maxWishLength)))
        wishViewModel.wish = wish
        isShowingAIResults = true
        recordSearch(modelContext, query: query, now: .now)
        Task { await wishViewModel.search() }
    }

    private func selectQuery(_ query: String) {
        viewModel.query = query
        recordSearch(modelContext, query: query, now: .now)
    }

    /// Waits until the user stops typing. Every keystroke cancels the previous wait.
    private func searchAfterPause() async {
        try? await Task.sleep(for: searchDelayAfterTyping)
        if Task.isCancelled {
            return
        }
        await viewModel.search()
    }
}

private struct SearchStartView: View {
    let searches: [SearchHistoryEntry]
    let selectQuery: (String) -> Void
    let clearHistory: () -> Void

    var body: some View {
        if searches.isEmpty {
            emptyState
        } else {
            historyList
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "Find a movie",
            systemImage: symbolNameSearch,
            description: Text("Search by title or keyword, or pick a genre.")
        )
    }

    private var historyList: some View {
        List { historySection }
            .listStyle(.plain)
    }

    private var historySection: some View {
        Section {
            ForEach(searches) { entry in
                SearchHistoryRow(entry: entry, selectQuery: selectQuery)
            }
        } header: {
            HStack {
                Text("Recent Searches")
                Spacer()
                Button("Clear", action: clearHistory)
            }
        }
    }
}

private struct SearchHistoryRow: View {
    let entry: SearchHistoryEntry
    let selectQuery: (String) -> Void

    var body: some View {
        Button {
            selectQuery(entry.query)
        } label: {
            Label(entry.query, systemImage: symbolNameHistory)
                .foregroundStyle(.primary)
        }
    }
}

/// Changes whenever the search input changes, which restarts the search task.
private func searchInputKey(_ query: String, _ selectedGenreId: Int) -> String {
    return String(selectedGenreId) + searchInputKeySeparator + query
}

/// Every genre from `genreTable` as a chip in one row that scrolls sideways.
/// Tapping a chip selects its genre, tapping it again clears the selection.
private struct GenreFilter: View {
    let selectedGenreId: Int
    let toggleGenre: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { chips }
    }

    private var chips: some View {
        HStack(spacing: spacingSmall) {
            ForEach(genreTable) { genre in
                genreFilterChip(genre.id)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, spacingSmall)
    }

    private func genreFilterChip(_ genreId: Int) -> some View {
        Button {
            toggleGenre(genreId)
        } label: {
            GenreChip(genreId: genreId, isSelected: genreId == selectedGenreId)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SearchView(
        viewModel: SearchViewModel(searchMovies: searchTMDBMovies),
        wishViewModel: WishSearchViewModel(
            parseWish: { _ in noMovieFilters },
            searchByFilters: { _ in [] },
            searchByText: { _, _ in [] }
        ),
        loadDetails: fetchMovieDetails
    )
    .modelContainer(for: storedModelTypes, inMemory: true)
}
