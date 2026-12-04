import Foundation
import Testing

@testable import MyNextMovie

@MainActor
struct TMDBTests {
    @Test func decodesSnakeCaseKeys() throws {
        let json = """
            {"results":[{"id":603,"title":"The Matrix","overview":"","release_date":"1999-03-31","poster_path":"/matrix.jpg","vote_average":8.2,"genre_ids":[28,878]}]}
            """.data(using: .utf8)!
        let movies = try decodeTMDBMovies(json)
        #expect(movies[0].releaseDate == "1999-03-31")
        #expect(movies[0].posterPath == "/matrix.jpg")
        #expect(movies[0].voteAverage == 8.2)
        #expect(movies[0].genreIds == [28, 878])
    }

    @Test func decodesMissingPosterAsNil() throws {
        let json = """
            {"results":[{"id":603,"title":"The Matrix","overview":"","release_date":"","poster_path":null,"vote_average":0,"genre_ids":[]}]}
            """.data(using: .utf8)!
        #expect(try decodeTMDBMovies(json)[0].posterPath == nil)
    }

    @Test func decodingFailsForOtherJSON() throws {
        let json = #"{"status_code":7}"#.data(using: .utf8)!
        #expect(throws: DecodingError.self) {
            try decodeTMDBMovies(json)
        }
    }

    @Test func popularURLHasAPIKey() {
        #expect(
            tmdbPopularURL(apiKey: "test-key")?.absoluteString
                == "https://api.themoviedb.org/3/movie/popular?api_key=test-key")
    }

    @Test func searchWithTextUsesSearchEndpoint() throws {
        let url = try #require(
            tmdbSearchURL(query: "matrix", genreId: noGenreId, apiKey: "test-key"))
        #expect(url.path() == "/3/search/movie")
        #expect(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(
                URLQueryItem(name: "query", value: "matrix")
            ) == true)
    }

    @Test func searchWithGenreOnlyUsesDiscoverEndpoint() throws {
        let url = try #require(
            tmdbSearchURL(query: "", genreId: genreIdAnimation, apiKey: "test-key"))
        #expect(url.path() == "/3/discover/movie")
        #expect(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(
                URLQueryItem(name: "with_genres", value: "16")
            ) == true)
    }

    @Test func searchTextIsPercentEncoded() throws {
        let url = try #require(
            tmdbSearchURL(query: "pan tadeusz", genreId: noGenreId, apiKey: "test-key"))
        #expect(url.absoluteString.contains("query=pan%20tadeusz"))
    }

    @Test func detailsURLAppendsEveryPart() throws {
        let url = try #require(tmdbMovieDetailsURL(movieId: 603, apiKey: "test-key"))
        #expect(url.path() == "/3/movie/603")
        #expect(url.absoluteString.contains("append_to_response"))
        for part in ["credits", "videos", "release_dates", "watch/providers", "recommendations"] {
            #expect(url.absoluteString.contains(part))
        }
    }

    @Test func okResponsePasses() throws {
        let url = try #require(URL(string: "https://api.themoviedb.org"))
        let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        try checkTMDBResponse(response)
    }

    @Test func unauthorizedResponseMentionsAPIKey() {
        let url = URL(string: "https://api.themoviedb.org")!
        let response = HTTPURLResponse(
            url: url, statusCode: 401, httpVersion: nil, headerFields: nil)!
        let error = #expect(throws: TMDBError.self) {
            try checkTMDBResponse(response)
        }
        #expect(error?.message.contains("API key") == true)
    }

    @Test func otherErrorResponseShowsStatus() {
        let url = URL(string: "https://api.themoviedb.org")!
        let response = HTTPURLResponse(
            url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!
        let error = #expect(throws: TMDBError.self) {
            try checkTMDBResponse(response)
        }
        #expect(error?.message.contains("404") == true)
    }
}
