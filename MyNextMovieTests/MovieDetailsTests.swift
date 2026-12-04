import Foundation
import Testing

@testable import MyNextMovie

@MainActor
struct MovieDetailsDecodingTests {
    @Test func decodesTaglineAndRuntime() throws {
        let details = try decodeMatrixDetails()
        #expect(details.id == 603)
        #expect(details.tagline == "Believe the unbelievable.")
        #expect(details.runtime == 136)
    }

    @Test func decodesCastWithAndWithoutPhoto() throws {
        let details = try decodeMatrixDetails()
        #expect(details.credits.cast[0].profilePath == "/keanu.jpg")
        #expect(details.credits.cast[1].profilePath == nil)
    }

    @Test func decodesWatchProvidersUnderSlashKey() throws {
        let details = try decodeMatrixDetails()
        let providers = try #require(details.watchProviders.results["PL"])
        #expect(providers.flatrate?.count == 1)
        #expect(providers.rent?.count == 1)
        #expect(providers.buy == nil)
    }

    @Test func decodesCountryCodeOfReleaseDates() throws {
        let details = try decodeMatrixDetails()
        #expect(details.releaseDates.results[0].countryCode == "PL")
    }

    @Test func decodesRecommendationsAsMovies() throws {
        let details = try decodeMatrixDetails()
        #expect(details.recommendations.results[0].title == "The Matrix Reloaded")
    }

    @Test func decodesAnnouncedMovieWithoutRuntime() throws {
        let details = try decodeTMDBMovieDetails(announcedMovieJSON)
        #expect(details.runtime == nil)
        #expect(formattedRuntime(details).isEmpty)
        #expect(!hasWatchProviders(watchProviders(details, regionCode: "PL")))
    }
}

@MainActor
struct MovieDetailsTests {
    @Test func runtimeInHoursAndMinutes() {
        #expect(formattedRuntime(makeDetails(runtime: 136)) == "2h 16m")
        #expect(formattedRuntime(makeDetails(runtime: 120)) == "2h 0m")
    }

    @Test func runtimeUnderAnHourHasOnlyMinutes() {
        #expect(formattedRuntime(makeDetails(runtime: 45)) == "45m")
    }

    @Test func runtimeIsEmptyWhenUnknown() {
        #expect(formattedRuntime(makeDetails(runtime: nil)).isEmpty)
        #expect(formattedRuntime(makeDetails(runtime: 0)).isEmpty)
    }

    @Test func directorsAreListedOnceEach() throws {
        #expect(directorNames(try decodeMatrixDetails()) == "Lana Wachowski, Lilly Wachowski")
    }

    @Test func directorsAreEmptyWithoutDirector() {
        let editor = CrewMember(id: 1, name: "Editor", job: "Editor")
        let details = makeDetails(crew: [editor])
        #expect(directorNames(details).isEmpty)
    }

    @Test func certificationSkipsEmptyOnes() {
        let polishDates = [
            ReleaseDate(
                certification: "",
                releaseDate: "2026-10-17T00:00:00.000Z",
                type: releaseTypeTheatrical
            ),
            ReleaseDate(
                certification: "16",
                releaseDate: "2026-10-17T00:00:00.000Z",
                type: releaseTypeTheatrical
            ),
        ]
        let americanDates = [
            ReleaseDate(
                certification: "R",
                releaseDate: "2026-10-17T00:00:00.000Z",
                type: releaseTypeTheatrical
            )
        ]
        let releaseDates = [
            CountryReleaseDates(countryCode: "PL", releaseDates: polishDates),
            CountryReleaseDates(countryCode: "US", releaseDates: americanDates),
        ]
        let details = makeDetails(releaseDates: releaseDates)
        #expect(ageCertification(details, regionCode: "PL") == "16")
        #expect(ageCertification(details, regionCode: "US") == "R")
    }

    @Test func certificationIsEmptyForOtherCountry() {
        #expect(ageCertification(makeDetails(), regionCode: "GB").isEmpty)
    }

    @Test func officialTrailerWins() throws {
        #expect(trailerKey(try decodeMatrixDetails()) == "official")
    }

    @Test func unofficialTrailerWhenNoOfficial() {
        let details = makeDetails(videos: [
            Video(key: "unofficial", site: "YouTube", type: "Trailer", official: false)
        ])
        #expect(trailerKey(details) == "unofficial")
    }

    @Test func trailerOnOtherSiteIsSkipped() {
        let details = makeDetails(videos: [
            Video(key: "vimeo", site: "Vimeo", type: "Trailer", official: true)
        ])
        #expect(trailerKey(details).isEmpty)
    }

    @Test func trailerURLPointsToYouTube() {
        let details = makeDetails(videos: [
            Video(key: "abc123", site: "YouTube", type: "Trailer", official: true)
        ])
        #expect(trailerURL(details) == URL(string: "https://www.youtube.com/watch?v=abc123"))
        #expect(hasTrailer(details))
    }

    @Test func factsLineAddsRuntimeAndCertification() {
        let polishDates = [
            ReleaseDate(
                certification: "16",
                releaseDate: "2026-10-17T00:00:00.000Z",
                type: releaseTypeTheatrical
            )
        ]
        let polishReleaseDates = [
            CountryReleaseDates(countryCode: "PL", releaseDates: polishDates)
        ]
        let details = makeDetails(runtime: 136, releaseDates: polishReleaseDates)
        #expect(
            movieFactsLine(testMovies[0], details, regionCode: "PL")
                == "1999 · ★ 8.2 · 2h 16m · 16"
        )
    }

    @Test func factsLineBeforeDetailsLoad() {
        #expect(
            movieFactsLine(testMovies[0], emptyMovieDetails, regionCode: "PL")
                == "1999 · ★ 8.2"
        )
    }

    @Test func profileURLIsNilWithoutPhoto() {
        let withoutPhoto = CastMember(id: 1, name: "Actor", character: "Role", profilePath: nil)
        let withPhoto = CastMember(
            id: 2, name: "Actor", character: "Role", profilePath: "/actor.jpg")
        #expect(profileURL(withoutPhoto) == nil)
        #expect(profileURL(withPhoto) == URL(string: tmdbProfileBaseURL + "/actor.jpg"))
    }
}

@MainActor
struct InCinemasTests {
    @Test func recentCinemaPremiereIsInCinemas() {
        #expect(
            isInCinemas(
                detailsForRelease("2026-10-17T00:00:00.000Z"), regionCode: "PL",
                today: cinemaTestToday))
    }

    @Test func limitedReleaseCountsToo() {
        let details = detailsForRelease(
            "2026-10-17T00:00:00.000Z", type: releaseTypeTheatricalLimited)
        #expect(isInCinemas(details, regionCode: "PL", today: cinemaTestToday))
    }

    @Test func oldPremiereIsNotInCinemas() {
        let details = detailsForRelease("2026-09-24T00:00:00.000Z")
        #expect(!isInCinemas(details, regionCode: "PL", today: cinemaTestToday))
    }

    @Test func futurePremiereIsNotInCinemasYet() {
        let details = detailsForRelease("2026-11-07T00:00:00.000Z")
        #expect(!isInCinemas(details, regionCode: "PL", today: cinemaTestToday))
    }

    @Test func digitalReleaseIsNotCinema() {
        let details = detailsForRelease("2026-10-17T00:00:00.000Z", type: 4)
        #expect(!isInCinemas(details, regionCode: "PL", today: cinemaTestToday))
    }

    @Test func premiereInAnotherCountryDoesNotCount() {
        let details = detailsForRelease("2026-10-17T00:00:00.000Z", countryCode: "US")
        #expect(!isInCinemas(details, regionCode: "PL", today: cinemaTestToday))
    }

    @Test func unreadableDateIsNotInCinemas() {
        let details = detailsForRelease("not-a-date")
        #expect(!isInCinemas(details, regionCode: "PL", today: cinemaTestToday))
    }
}

private let matrixJSON = """
    {
        "id": 603,
        "tagline": "Believe the unbelievable.",
        "runtime": 136,
        "credits": {
            "cast": [
                {"id": 6384, "name": "Keanu Reeves", "character": "Neo", "profile_path": "/keanu.jpg"},
                {"id": 6385, "name": "Unknown Actor", "character": "Extra", "profile_path": null}
            ],
            "crew": [
                {"id": 9340, "name": "Lana Wachowski", "job": "Director"},
                {"id": 9340, "name": "Lana Wachowski", "job": "Director"},
                {"id": 9341, "name": "Lilly Wachowski", "job": "Director"}
            ]
        },
        "videos": {"results": [
            {"key": "unofficial", "site": "YouTube", "type": "Trailer", "official": false},
            {"key": "official", "site": "YouTube", "type": "Trailer", "official": true}
        ]},
        "release_dates": {"results": [{"iso_3166_1": "PL", "release_dates": [
            {"certification": "", "release_date": "2026-10-17T00:00:00.000Z", "type": 3},
            {"certification": "16", "release_date": "2026-10-17T00:00:00.000Z", "type": 3}
        ]}]},
        "watch/providers": {"results": {"PL": {
            "link": "https://www.themoviedb.org/movie/603",
            "flatrate": [{"provider_id": 119, "provider_name": "Amazon Prime Video", "logo_path": "/prime.png"}],
            "rent": [{"provider_id": 2, "provider_name": "Apple TV", "logo_path": null}]
        }}},
        "recommendations": {"results": [
            {"id": 604, "title": "The Matrix Reloaded", "overview": "", "release_date": "2003-05-15", "poster_path": null, "vote_average": 7.0, "genre_ids": [28, 878]}
        ]}
    }
    """.data(using: .utf8)!

private let announcedMovieJSON = """
    {"id": 1, "tagline": "", "runtime": null,
     "credits": {"cast": [], "crew": []},
     "videos": {"results": []},
     "release_dates": {"results": []},
     "watch/providers": {"results": {}},
     "recommendations": {"results": []}}
    """.data(using: .utf8)!

@MainActor
private func decodeMatrixDetails() throws -> MovieDetails {
    try decodeTMDBMovieDetails(matrixJSON)
}

@MainActor
private func makeDetails(
    runtime: Int? = nil,
    crew: [CrewMember] = [],
    releaseDates: [CountryReleaseDates] = [],
    videos: [Video] = []
) -> MovieDetails {
    MovieDetails(
        id: 603,
        tagline: "",
        runtime: runtime,
        credits: Credits(cast: [], crew: crew),
        videos: VideoList(results: videos),
        releaseDates: ReleaseDateList(results: releaseDates),
        watchProviders: WatchProviderList(results: [:]),
        recommendations: TMDBMoviePage(results: [])
    )
}

@MainActor
private func detailsForRelease(
    _ releaseDate: String,
    type: Int = releaseTypeTheatrical,
    countryCode: String = "PL"
) -> MovieDetails {
    let date = ReleaseDate(certification: "", releaseDate: releaseDate, type: type)
    let country = CountryReleaseDates(countryCode: countryCode, releaseDates: [date])
    return makeDetails(releaseDates: [country])
}

private let cinemaTestToday = Date(timeIntervalSince1970: 1_793_923_200)
