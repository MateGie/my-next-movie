import Foundation
import SwiftData

let tmdbScheme = "https"
let tmdbHost = "api.themoviedb.org"
let tmdbPopularPath = "/3/movie/popular"
let tmdbSearchPath = "/3/search/movie"
let tmdbDiscoverPath = "/3/discover/movie"

private let parameterNameAPIKey = "api_key"
private let parameterNameQuery = "query"
private let parameterNameWithGenres = "with_genres"

let httpStatusOK = 200
let httpStatusUnauthorized = 401

/// One page of a TMDB movie list.
nonisolated struct TMDBMoviePage: Decodable {
    let results: [Movie]
}

/// Error returned by TMDB, e.g. for a missing or invalid API key.
nonisolated struct TMDBError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Address of a TMDB request. `api_key` goes first, then `parameters`.
/// `nil` when the key is empty: the request cannot be sent.
func tmdbURL(path: String, parameters: [URLQueryItem], apiKey: String) -> URL? {
    if apiKey.isEmpty {
        return nil
    }
    var components = URLComponents()
    components.scheme = tmdbScheme
    components.host = tmdbHost
    components.path = path
    components.queryItems = [URLQueryItem(name: parameterNameAPIKey, value: apiKey)] + parameters
    return components.url
}

/// Address of the list of popular movies.
func tmdbPopularURL(apiKey: String) -> URL? {
    return tmdbURL(path: tmdbPopularPath, parameters: [], apiKey: apiKey)
}

/// Address of a movie search. With text it goes to `/search/movie`,
/// without text it goes to `/discover/movie` filtered by genre.
func tmdbSearchURL(query: String, genreId: Int, apiKey: String) -> URL? {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    if trimmedQuery.isEmpty {
        let parameters = [URLQueryItem(name: parameterNameWithGenres, value: String(genreId))]
        return tmdbURL(path: tmdbDiscoverPath, parameters: parameters, apiKey: apiKey)
    }
    let parameters = [URLQueryItem(name: parameterNameQuery, value: trimmedQuery)]
    return tmdbURL(path: tmdbSearchPath, parameters: parameters, apiKey: apiKey)
}

/// Address of a movie with details appended in one request.
func tmdbMovieDetailsURL(movieId: Int, apiKey: String) -> URL? {
    let parameters = [
        URLQueryItem(name: appendToResponseParameter, value: appendToResponseValue)
    ]
    return tmdbURL(path: movieDetailsPath + String(movieId), parameters: parameters, apiKey: apiKey)
}

/// Decodes one page of a TMDB movie list.
func decodeTMDBMovies(_ data: Data) throws -> [Movie] {
    let decoder = makeTMDBDecoder()
    let page = try decoder.decode(TMDBMoviePage.self, from: data)
    return page.results
}

/// Decodes movie details.
func decodeTMDBMovieDetails(_ data: Data) throws -> MovieDetails {
    let decoder = makeTMDBDecoder()
    return try decoder.decode(MovieDetails.self, from: data)
}

/// Throws when the response code is not `200`.
func checkTMDBResponse(_ response: URLResponse) throws {
    let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
    if statusCode == httpStatusOK {
        return
    }
    if statusCode == httpStatusUnauthorized {
        throw TMDBError(message: "TMDB error: the API key is missing or invalid.")
    }
    throw TMDBError(message: "TMDB error: status code \(statusCode).")
}

/// Sends the request, checks the status code and returns the data.
private func fetchTMDBData(_ address: URL?) async throws -> Data {
    guard let address else {
        throw TMDBError(message: "Missing TMDB API key. Add it to Config/Secrets.xcconfig.")
    }
    let (data, response) = try await URLSession.shared.data(from: address)
    try checkTMDBResponse(response)
    return data
}

/// Popular movies from TMDB.
func fetchPopularMovies() async throws -> [Movie] {
    let address = tmdbPopularURL(apiKey: tmdbAPIKey())
    let data = try await fetchTMDBData(address)
    return try decodeTMDBMovies(data)
}

/// Popular movies from TMDB, falling back to the last response when offline.
func loadPopularMovies(cache: ModelContext) async throws -> [Movie] {
    let address = tmdbPopularURL(apiKey: tmdbAPIKey())
    let data = try await fetchWithCacheFallback(cache, key: "popular") {
        try await fetchTMDBData(address)
    }
    return try decodeTMDBMovies(data)
}

/// Search of TMDB movies by text and genre.
func searchTMDBMovies(query: String, genreId: Int) async throws -> [Movie] {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    let address = tmdbSearchURL(query: trimmedQuery, genreId: genreId, apiKey: tmdbAPIKey())
    let data = try await fetchTMDBData(address)
    let movies = try decodeTMDBMovies(data)
    if !trimmedQuery.isEmpty && genreId != noGenreId {
        return filterMovies(movies, query: "", genreId: genreId)
    }
    return movies
}

/// Movie details from TMDB.
func fetchMovieDetails(movieId: Int) async throws -> MovieDetails {
    let address = tmdbMovieDetailsURL(movieId: movieId, apiKey: tmdbAPIKey())
    let data = try await fetchTMDBData(address)
    return try decodeTMDBMovieDetails(data)
}

/// Movie details from TMDB, falling back to the last response when offline.
func loadTMDBMovieDetails(movieId: Int, cache: ModelContext) async throws -> MovieDetails {
    let address = tmdbMovieDetailsURL(movieId: movieId, apiKey: tmdbAPIKey())
    let data = try await fetchWithCacheFallback(cache, key: "movie/\(movieId)") {
        try await fetchTMDBData(address)
    }
    return try decodeTMDBMovieDetails(data)
}

private func makeTMDBDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}

private let movieDetailsPath = "/3/movie/"
private let appendToResponseParameter = "append_to_response"
private let appendToResponseValue = "credits,videos,release_dates,watch/providers,recommendations"
