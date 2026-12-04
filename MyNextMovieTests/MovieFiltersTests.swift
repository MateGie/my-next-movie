import Foundation
import Testing

@testable import MyNextMovie

@MainActor
struct MovieFiltersValidationTests {
    @Test func keepsValidFilters() {
        let filters = MovieFilters(
            genreIds: [genreIdComedy],
            fromYear: 1990,
            toYear: 1999,
            people: ["Keanu Reeves"],
            keywords: ["heist"],
            title: "Matrix"
        )
        #expect(validatedFilters(filters, currentYear: 2026) == filters)
    }

    @Test func dropsUnknownAndRepeatedGenres() {
        let filters = makeFilters(genreIds: [genreIdComedy, -1, genreIdComedy])
        #expect(validatedFilters(filters, currentYear: 2026).genreIds == [genreIdComedy])
    }

    @Test func keepsAtMostThreeOfEach() {
        let filters = makeFilters(
            genreIds: [genreIdAction, genreIdComedy, genreIdDrama, genreIdCrime],
            people: ["A", "B", "C", "D"],
            keywords: ["a", "b", "c", "d"]
        )
        let validated = validatedFilters(filters, currentYear: 2026)
        #expect(validated.genreIds == [genreIdAction, genreIdComedy, genreIdDrama])
        #expect(validated.people == ["A", "B", "C"])
        #expect(validated.keywords == ["a", "b", "c"])
    }

    @Test func dropsYearsOutOfRange() {
        let filters = makeFilters(fromYear: 1879, toYear: 2032)
        let validated = validatedFilters(filters, currentYear: 2026)
        #expect(validated.fromYear == noYear)
        #expect(validated.toYear == noYear)
    }

    @Test func swapsYearsInWrongOrder() {
        let filters = makeFilters(fromYear: 2000, toYear: 1990)
        let validated = validatedFilters(filters, currentYear: 2026)
        #expect(validated.fromYear == 1990)
        #expect(validated.toYear == 2000)
    }

    @Test func trimsAndDropsEmptyOrRepeatedNames() {
        let filters = makeFilters(
            people: [" Keanu Reeves ", "", "keanu reeves", "Lana Wachowski"],
            keywords: [" time travel ", "time travel", " "],
            title: " Matrix "
        )
        let validated = validatedFilters(filters, currentYear: 2026)
        #expect(validated.people == ["Keanu Reeves", "Lana Wachowski"])
        #expect(validated.keywords == ["time travel"])
        #expect(validated.title == "Matrix")
    }

    @Test func emptyFiltersHaveNoFilter() {
        #expect(!hasAnyFilter(noMovieFilters))
    }

    @Test func onlyUnknownGenresLeaveNoFilter() {
        let filters = validatedFilters(makeFilters(genreIds: [-1]), currentYear: 2026)
        #expect(!hasAnyFilter(filters))
    }
}

@MainActor
struct MovieFiltersTextTests {
    @Test func summaryListsEveryFilter() {
        let filters = MovieFilters(
            genreIds: [genreIdComedy],
            fromYear: 1990,
            toYear: 1999,
            people: ["Keanu Reeves"],
            keywords: ["time travel"],
            title: "The Matrix"
        )
        #expect(
            filtersSummary(filters)
                == "Comedy · 1990–1999 · Keanu Reeves · time travel · The Matrix"
        )
    }

    @Test func yearRangeTextCoversEveryCase() {
        #expect(yearRangeText(fromYear: noYear, toYear: noYear).isEmpty)
        #expect(yearRangeText(fromYear: 1999, toYear: 1999) == "1999")
        #expect(yearRangeText(fromYear: 1990, toYear: 1999) == "1990–1999")
        #expect(yearRangeText(fromYear: 1990, toYear: noYear) == "1990 or later")
        #expect(yearRangeText(fromYear: noYear, toYear: 1999) == "up to 1999")
    }

    @Test func decodesAnswerOfTheFunction() throws {
        let data = """
            {"genreIds":[35],"fromYear":1990,"toYear":1999,"people":["Keanu Reeves"],"keywords":[],"title":""}
            """.data(using: .utf8)!
        let filters = try JSONDecoder().decode(MovieFilters.self, from: data)
        #expect(filters.genreIds == [genreIdComedy])
        #expect(filters.people == ["Keanu Reeves"])
    }

    @Test func errorAnswerShowsItsMessage() {
        let data = #"{"message":"Try again tomorrow."}"#.data(using: .utf8)!
        #expect(functionErrorMessage(statusCode: 429, data: data) == "Try again tomorrow.")
        #expect(
            functionErrorMessage(statusCode: 502, data: Data())
                == "AI search failed with status 502.")
    }
}

@MainActor
struct DiscoverRequestTests {
    @Test func withoutFiltersHasNoParameters() {
        let request = tmdbDiscoverRequest(noMovieFilters, personIds: [], keywordIds: [])
        #expect(request.path == tmdbPathDiscoverMovies)
        #expect(request.parameters.isEmpty)
    }

    @Test func anyGenreAndKeywordButEveryPerson() {
        let filters = makeFilters(genreIds: [genreIdComedy, genreIdDrama])
        let request = tmdbDiscoverRequest(filters, personIds: [10, 20], keywordIds: [4, 5])
        #expect(parameter("with_genres", in: request) == "35|18")
        #expect(parameter("with_keywords", in: request) == "4|5")
        #expect(parameter("with_people", in: request) == "10,20")
    }

    @Test func yearsCoverWholeYears() {
        let request = tmdbDiscoverRequest(
            makeFilters(fromYear: 1990, toYear: 1999),
            personIds: [],
            keywordIds: []
        )
        #expect(parameter("primary_release_date.gte", in: request) == "1990-01-01")
        #expect(parameter("primary_release_date.lte", in: request) == "1999-12-31")
    }

    @Test func nameSearchSendsTheName() {
        let request = tmdbNameSearchRequest(path: tmdbPathSearchPeople, name: "Keanu Reeves")
        #expect(request.path == tmdbPathSearchPeople)
        #expect(parameter("query", in: request) == "Keanu Reeves")
    }

    @Test func firstIdIsTheBestMatch() throws {
        let data = #"{"results":[{"id":6384},{"id":1}]}"#.data(using: .utf8)!
        #expect(try decodeFirstTMDBId(data) == 6384)
        #expect(try decodeFirstTMDBId(#"{"results":[]}"#.data(using: .utf8)!) == noTMDBId)
    }
}

@MainActor
private func makeFilters(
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

private func parameter(_ name: String, in request: TMDBRequest) -> String? {
    request.parameters.first(where: { $0.name == name })?.value
}
