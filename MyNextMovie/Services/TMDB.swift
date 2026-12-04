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

let tmdbPathDiscoverMovies = tmdbDiscoverPath
let tmdbPathSearchPeople = "/3/search/person"
let tmdbPathSearchKeywords = "/3/search/keyword"
let noTMDBId = 0

nonisolated struct TMDBRequest: Equatable {
    let path: String
    let parameters: [URLQueryItem]
}

typealias TMDBFetch = @MainActor (_ request: TMDBRequest) async throws -> Data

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

func requireTMDBAPIKey() throws -> String {
    let apiKey = tmdbAPIKey()
    guard !apiKey.isEmpty else {
        throw TMDBError(message: "Missing TMDB API key. Add it to Config/Secrets.xcconfig.")
    }
    return apiKey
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

func searchTMDBMoviesByFilters(_ filters: MovieFilters) async throws -> [Movie] {
    try await searchMoviesByFilters(filters, fetch: fetchTMDBRequest)
}

@MainActor
func searchMoviesByFilters(
    _ filters: MovieFilters,
    fetch: @escaping TMDBFetch
) async throws -> [Movie] {
    let title = filters.title.trimmingCharacters(in: .whitespacesAndNewlines)
    if !title.isEmpty {
        let request = tmdbNameSearchRequest(path: tmdbSearchPath, name: title)
        let movies = try await decodeTMDBMovies(fetch(request))
        return moviesMatchingFilters(movies, filters)
    }

    async let personIds = lookupTMDBIds(filters.people, path: tmdbPathSearchPeople, fetch: fetch)
    async let keywordIds = lookupTMDBIds(
        filters.keywords, path: tmdbPathSearchKeywords, fetch: fetch)
    let resolvedPersonIds = try await personIds
    let resolvedKeywordIds = try await keywordIds

    if !filters.people.isEmpty, resolvedPersonIds.contains(noTMDBId) {
        return []
    }
    let request = tmdbDiscoverRequest(
        filters,
        personIds: resolvedPersonIds,
        keywordIds: resolvedKeywordIds.filter { $0 != noTMDBId }
    )
    guard !request.parameters.isEmpty else { return [] }
    return try decodeTMDBMovies(await fetch(request))
}

func tmdbDiscoverRequest(
    _ filters: MovieFilters,
    personIds: [Int],
    keywordIds: [Int]
) -> TMDBRequest {
    var parameters: [URLQueryItem] = []
    if !filters.genreIds.isEmpty {
        parameters.append(
            URLQueryItem(
                name: "with_genres", value: filters.genreIds.map(String.init).joined(separator: "|")
            )
        )
    }
    if !personIds.isEmpty {
        parameters.append(
            URLQueryItem(
                name: "with_people", value: personIds.map(String.init).joined(separator: ","))
        )
    }
    if !keywordIds.isEmpty {
        parameters.append(
            URLQueryItem(
                name: "with_keywords", value: keywordIds.map(String.init).joined(separator: "|"))
        )
    }
    if filters.fromYear != noYear {
        parameters.append(
            URLQueryItem(
                name: "primary_release_date.gte",
                value: String(format: "%04d-01-01", filters.fromYear))
        )
    }
    if filters.toYear != noYear {
        parameters.append(
            URLQueryItem(
                name: "primary_release_date.lte",
                value: String(format: "%04d-12-31", filters.toYear))
        )
    }
    return TMDBRequest(path: tmdbPathDiscoverMovies, parameters: parameters)
}

func tmdbNameSearchRequest(path: String, name: String) -> TMDBRequest {
    TMDBRequest(path: path, parameters: [URLQueryItem(name: parameterNameQuery, value: name)])
}

func decodeFirstTMDBId(_ data: Data) throws -> Int {
    try JSONDecoder().decode(TMDBIdSearchResults.self, from: data).results.first?.id ?? noTMDBId
}

func fetchTMDBRequest(_ request: TMDBRequest) async throws -> Data {
    let apiKey = try requireTMDBAPIKey()
    let address = tmdbURL(path: request.path, parameters: request.parameters, apiKey: apiKey)
    return try await fetchTMDBData(address)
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

@MainActor
private func lookupTMDBIds(
    _ names: [String],
    path: String,
    fetch: @escaping TMDBFetch
) async throws -> [Int] {
    try await withThrowingTaskGroup(of: (Int, Int).self) { group in
        for (index, name) in names.enumerated() {
            group.addTask {
                let request = await tmdbNameSearchRequest(path: path, name: name)
                let data = try await fetch(request)
                let id = try await decodeFirstTMDBId(data)
                return (index, id)
            }
        }
        var ids = Array(repeating: noTMDBId, count: names.count)
        for try await (index, id) in group {
            ids[index] = id
        }
        return ids
    }
}

private nonisolated struct TMDBIdSearchResults: Decodable {
    let results: [TMDBId]
}

private nonisolated struct TMDBId: Decodable {
    let id: Int
}

private let movieDetailsPath = "/3/movie/"
private let appendToResponseParameter = "append_to_response"
private let appendToResponseValue = "credits,videos,release_dates,watch/providers,recommendations"
