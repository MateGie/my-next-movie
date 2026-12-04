import Foundation
import Observation

@Observable
final class WishSearchViewModel {
    var wish = ""
    private(set) var state = LoadState.idle
    private(set) var movies: [Movie] = []
    private(set) var errorMessage = ""
    private(set) var filters = noMovieFilters
    private(set) var plainSearchReason = ""

    private let parseWish: MovieWishParser
    private let searchByFilters: FilteredMovieSearch
    private let searchByText: MovieSearch
    private let currentYear: Int

    var isPlainSearch: Bool {
        !plainSearchReason.isEmpty
    }

    var canSearch: Bool {
        !wish.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && state != .loading
    }

    init(
        parseWish: @escaping MovieWishParser,
        searchByFilters: @escaping FilteredMovieSearch,
        searchByText: @escaping MovieSearch,
        currentYear: Int = yearOfToday()
    ) {
        self.parseWish = parseWish
        self.searchByFilters = searchByFilters
        self.searchByText = searchByText
        self.currentYear = currentYear
    }

    func search() async {
        let trimmedWish = wish.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedWish.isEmpty else { return }

        state = .loading
        errorMessage = ""
        filters = noMovieFilters
        plainSearchReason = ""

        let parsedFilters: MovieFilters
        do {
            parsedFilters = try await parseWish(trimmedWish)
        } catch {
            plainSearchReason = error.localizedDescription
            await searchByPlainText(trimmedWish)
            return
        }

        filters = validatedFilters(parsedFilters, currentYear: currentYear)
        guard hasAnyFilter(filters) else {
            plainSearchReason = "No filters found. Searching by title."
            await searchByPlainText(trimmedWish)
            return
        }

        do {
            movies = try await searchByFilters(filters)
            state = .loaded
        } catch {
            fail(error)
        }
    }

    private func searchByPlainText(_ text: String) async {
        do {
            movies = try await searchByText(text, noGenreId)
            state = .loaded
        } catch {
            fail(error)
        }
    }

    private func fail(_ error: Error) {
        errorMessage = error.localizedDescription
        state = .failed
    }
}
