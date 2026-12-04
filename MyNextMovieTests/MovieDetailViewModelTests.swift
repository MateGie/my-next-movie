import Testing

@testable import MyNextMovie

@MainActor
struct MovieDetailViewModelTests {
    @Test func startsIdleWithEmptyDetails() {
        let viewModel = MovieDetailViewModel(movieId: 603, loadDetails: { _ in emptyMovieDetails })

        #expect(viewModel.state == .idle)
        #expect(viewModel.details.credits.cast.isEmpty)
    }

    @Test func loadsDetailsOfItsMovie() async {
        var receivedId = 0
        let viewModel = MovieDetailViewModel(movieId: 603) { movieId in
            receivedId = movieId
            return testMovieDetails
        }

        await viewModel.load()

        #expect(receivedId == 603)
        #expect(viewModel.state == .loaded)
    }

    @Test func showsErrorWhenLoadingFails() async {
        let viewModel = MovieDetailViewModel(movieId: 603) { _ in
            throw NoConnection()
        }

        await viewModel.load()

        #expect(viewModel.state == .failed)
        #expect(viewModel.errorMessage == "No connection")
    }

    @Test func loadIfNeededLoadsOnlyOnce() async {
        var loadCount = 0
        let viewModel = MovieDetailViewModel(movieId: 603) { _ in
            loadCount += 1
            return testMovieDetails
        }

        await viewModel.loadIfNeeded()
        await viewModel.loadIfNeeded()

        #expect(loadCount == 1)
    }
}
