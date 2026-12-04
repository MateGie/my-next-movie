import Foundation
import Testing

@testable import MyNextMovie

@MainActor
struct FilteredSearchTests {
    @Test func namesBecomeIdsInOneDiscoverRequest() async throws {
        let fetcher = FilteredSearchStub(
            personIds: ["Keanu Reeves": 6384],
            keywordIds: ["heist": 123]
        )
        let filters = testFilters(
            genreIds: [genreIdComedy],
            fromYear: 1990,
            toYear: 1999,
            people: ["Keanu Reeves"],
            keywords: ["heist"]
        )

        _ = try await searchMoviesByFilters(filters, fetch: fetcher.fetch)

        let discoverRequests = fetcher.requests.filter { $0.path == tmdbPathDiscoverMovies }
        #expect(discoverRequests.count == 1)
        #expect(requestParameter("with_people", in: discoverRequests[0]) == "6384")
        #expect(requestParameter("with_keywords", in: discoverRequests[0]) == "123")
    }

    @Test func looksUpEveryNameAtOnce() async throws {
        let fetcher = FilteredSearchStub(
            personIds: ["Keanu Reeves": 6384, "Lana Wachowski": 9340],
            keywordIds: ["heist": 10, "time travel": 20]
        )
        let filters = testFilters(
            people: ["Keanu Reeves", "Lana Wachowski"],
            keywords: ["heist", "time travel"]
        )

        _ = try await searchMoviesByFilters(filters, fetch: fetcher.fetch)

        let peopleQueries = fetcher.requests
            .filter { $0.path == tmdbPathSearchPeople }
            .compactMap { requestParameter("query", in: $0) }
        let keywordQueries = fetcher.requests
            .filter { $0.path == tmdbPathSearchKeywords }
            .compactMap { requestParameter("query", in: $0) }
        #expect(Set(peopleQueries) == Set(["Keanu Reeves", "Lana Wachowski"]))
        #expect(Set(keywordQueries) == Set(["heist", "time travel"]))
    }

    @Test func unknownPersonFindsNothing() async throws {
        let fetcher = FilteredSearchStub()
        let movies = try await searchMoviesByFilters(
            testFilters(people: ["Unknown Person"]),
            fetch: fetcher.fetch
        )
        #expect(movies.isEmpty)
        #expect(!fetcher.requests.contains { $0.path == tmdbPathDiscoverMovies })
    }

    @Test func onlyUnknownKeywordsFindNothing() async throws {
        let fetcher = FilteredSearchStub()
        let movies = try await searchMoviesByFilters(
            testFilters(keywords: ["unknown topic"]),
            fetch: fetcher.fetch
        )
        #expect(movies.isEmpty)
        #expect(!fetcher.requests.contains { $0.path == tmdbPathDiscoverMovies })
    }

    @Test func unknownKeywordNextToGenreStillSearches() async throws {
        let fetcher = FilteredSearchStub()
        _ = try await searchMoviesByFilters(
            testFilters(genreIds: [genreIdComedy], keywords: ["unknown topic"]),
            fetch: fetcher.fetch
        )
        let discover = try #require(fetcher.requests.first { $0.path == tmdbPathDiscoverMovies })
        #expect(requestParameter("with_genres", in: discover) == String(genreIdComedy))
        #expect(requestParameter("with_keywords", in: discover) == nil)
    }

    @Test func titleSearchKeepsYearsAndGenres() async throws {
        let fetcher = FilteredSearchStub()
        let movies = try await searchMoviesByFilters(
            testFilters(
                genreIds: [genreIdAction],
                fromYear: 1990,
                toYear: 2000,
                title: "matrix"
            ),
            fetch: fetcher.fetch
        )
        #expect(movies.map(\.title) == ["The Matrix"])
        #expect(fetcher.requests.count == 1)
        #expect(fetcher.requests[0].path == tmdbSearchPath)
        #expect(requestParameter("query", in: fetcher.requests[0]) == "matrix")
    }
}

@MainActor
struct MoviesMatchingFiltersTests {
    @Test func withoutGenresAndYearsAllMatch() {
        #expect(moviesMatchingFilters(testMovies, noMovieFilters) == testMovies)
    }

    @Test func anyOfTheGenresMatches() {
        let filters = testFilters(genreIds: [genreIdAnimation, genreIdDrama])
        let matched = moviesMatchingFilters(testMovies, filters)
        #expect(matched.contains(testMovies[2]))
        #expect(matched.contains(testMovies[4]))
        #expect(!matched.contains(testMovies[0]))
    }

    @Test func movieWithoutYearDoesNotMatchYears() {
        let movie = Movie(
            id: 1,
            title: "Unknown year",
            overview: "",
            releaseDate: "",
            posterPath: nil,
            voteAverage: 0,
            genreIds: []
        )
        #expect(moviesMatchingFilters([movie], testFilters(fromYear: 1990)).isEmpty)
    }

    @Test func yearsIncludeBothEnds() {
        let filters = testFilters(fromYear: 1994, toYear: 1999)
        let matched = moviesMatchingFilters(testMovies, filters)
        #expect(matched.contains(testMovies[0]))
        #expect(matched.contains(testMovies[3]))
        #expect(!matched.contains(testMovies[1]))
    }
}

@MainActor
private final class FilteredSearchStub {
    var requests: [TMDBRequest] = []
    let personIds: [String: Int]
    let keywordIds: [String: Int]

    init(personIds: [String: Int] = [:], keywordIds: [String: Int] = [:]) {
        self.personIds = personIds
        self.keywordIds = keywordIds
    }

    func fetch(_ request: TMDBRequest) async throws -> Data {
        requests.append(request)
        let query = requestParameter("query", in: request) ?? ""
        if request.path == tmdbPathSearchPeople {
            return try idResponse(personIds[query])
        }
        if request.path == tmdbPathSearchKeywords {
            return try idResponse(keywordIds[query])
        }
        return try movieResponse(testMovies)
    }
}

@MainActor
private func testFilters(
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

private func requestParameter(_ name: String, in request: TMDBRequest) -> String? {
    request.parameters.first(where: { $0.name == name })?.value
}

private func idResponse(_ id: Int?) throws -> Data {
    let results: [[String: Int]] = id.map { [["id": $0]] } ?? []
    return try JSONSerialization.data(withJSONObject: ["results": results])
}

private func movieResponse(_ movies: [Movie]) throws -> Data {
    struct Response: Encodable {
        let results: [Movie]
    }
    return try JSONEncoder().encode(Response(results: movies))
}
