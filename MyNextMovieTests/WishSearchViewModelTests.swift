import Testing

@testable import MyNextMovie

@MainActor
struct WishSearchViewModelTests {
    @Test func searchesWithTheFiltersOfTheModel() async {
        let expected = wishFilters(genreIds: [genreIdComedy], fromYear: 1990, toYear: 1999)
        var receivedFilters = noMovieFilters
        let viewModel = makeWishViewModel(
            parseWish: { _ in expected },
            searchByFilters: { filters in
                receivedFilters = filters
                return testMovies
            }
        )
        viewModel.wish = "something funny from the 90s"

        await viewModel.search()

        #expect(receivedFilters == expected)
        #expect(viewModel.movies == testMovies)
        #expect(viewModel.state == .loaded)
        #expect(!viewModel.isPlainSearch)
    }

    @Test func checksTheModelAnswerBeforeSearching() async {
        var receivedFilters = noMovieFilters
        var textSearchCount = 0
        let modelAnswer = wishFilters(
            genreIds: [genreIdComedy, -1],
            fromYear: 2027,
            toYear: 1990,
            people: [" Keanu Reeves ", "keanu reeves"]
        )
        let viewModel = makeWishViewModel(
            parseWish: { _ in modelAnswer },
            searchByFilters: { filters in
                receivedFilters = filters
                return []
            },
            searchByText: { _, _ in
                textSearchCount += 1
                return []
            }
        )
        viewModel.wish = "Keanu movies"

        await viewModel.search()

        #expect(receivedFilters.genreIds == [genreIdComedy])
        #expect(receivedFilters.fromYear == 1990)
        #expect(receivedFilters.toYear == 2027)
        #expect(receivedFilters.people == ["Keanu Reeves"])
        #expect(textSearchCount == 0)
    }

    @Test func fallsBackToTextSearchWhenTheModelFails() async {
        var receivedText = ""
        var receivedGenreId = genreIdComedy
        let viewModel = makeWishViewModel(
            parseWish: { _ in throw NoConnection() },
            searchByText: { text, genreId in
                receivedText = text
                receivedGenreId = genreId
                return testMovies
            }
        )
        viewModel.wish = "  matrix  "

        await viewModel.search()

        #expect(receivedText == "matrix")
        #expect(receivedGenreId == noGenreId)
        #expect(viewModel.isPlainSearch)
        #expect(viewModel.plainSearchReason == "No connection")
        #expect(viewModel.state == .loaded)
    }

    @Test func fallsBackToTextSearchWithoutFilters() async {
        var textSearchCount = 0
        let viewModel = makeWishViewModel(
            parseWish: { _ in noMovieFilters },
            searchByText: { _, genreId in
                textSearchCount += 1
                #expect(genreId == noGenreId)
                return []
            }
        )
        viewModel.wish = "matrix"

        await viewModel.search()

        #expect(textSearchCount == 1)
        #expect(viewModel.isPlainSearch)
        #expect(viewModel.state == .loaded)
    }

    @Test func showsErrorWhenTheMovieSearchFails() async {
        let viewModel = makeWishViewModel(
            parseWish: { _ in wishFilters(genreIds: [genreIdComedy]) },
            searchByFilters: { _ in throw NoConnection() }
        )
        viewModel.wish = "a comedy"

        await viewModel.search()

        #expect(viewModel.state == .failed)
        #expect(viewModel.errorMessage == "No connection")
    }

    @Test func emptyWishDoesNothing() async {
        var parseCount = 0
        let viewModel = makeWishViewModel(parseWish: { _ in
            parseCount += 1
            return noMovieFilters
        })
        viewModel.wish = " \n "

        await viewModel.search()

        #expect(parseCount == 0)
        #expect(viewModel.state == .idle)
    }

    @Test func nextSearchForgetsThePlainSearchReason() async {
        var shouldFail = true
        let parser: MovieWishParser = { _ in
            guard !shouldFail else { throw NoConnection() }
            return wishFilters(genreIds: [genreIdComedy])
        }
        let viewModel = makeWishViewModel(
            parseWish: parser
        )
        viewModel.wish = "first wish"

        await viewModel.search()
        #expect(viewModel.isPlainSearch)

        shouldFail = false
        viewModel.wish = "second wish"
        await viewModel.search()

        #expect(!viewModel.isPlainSearch)
        #expect(viewModel.plainSearchReason.isEmpty)
    }
}

@MainActor
private func makeWishViewModel(
    parseWish: @escaping MovieWishParser = { _ in noMovieFilters },
    searchByFilters: @escaping FilteredMovieSearch = { _ in testMovies },
    searchByText: @escaping MovieSearch = { _, _ in testMovies }
) -> WishSearchViewModel {
    WishSearchViewModel(
        parseWish: parseWish,
        searchByFilters: searchByFilters,
        searchByText: searchByText,
        currentYear: 2026
    )
}

@MainActor
private func wishFilters(
    genreIds: [Int] = [],
    fromYear: Int = noYear,
    toYear: Int = noYear,
    people: [String] = [],
    keywords: [String] = [],
    title: String = ""
) -> MovieFilters {
    MovieFilters(
        genreIds: genreIds,
        fromYear: fromYear,
        toYear: toYear,
        people: people,
        keywords: keywords,
        title: title
    )
}
