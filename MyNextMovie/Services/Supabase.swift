import Foundation
import Supabase

let supabaseSavedMoviesTable = "saved_movies"
let supabaseMovieIdColumn = "id"
let supabaseSavedAtColumn = "saved_at"
let supabaseSavedMoviesConflictKey = "user_id,id"
let supabaseFunctionMovieFilters = "movie-filters"
let minimumPasswordLength = 6
let testAccountEmail = "test@test.test"
let testAccountPassword = "test"

nonisolated struct SupabaseError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

nonisolated struct MovieWishRequest: Encodable {
    let wish: String
}

nonisolated struct CloudSavedMovie: Codable, Equatable {
    let id: Int
    let title: String
    let overview: String
    let releaseDate: String
    let posterPath: String?
    let voteAverage: Double
    let genreIds: [Int]
    let savedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case overview
        case releaseDate = "release_date"
        case posterPath = "poster_path"
        case voteAverage = "vote_average"
        case genreIds = "genre_ids"
        case savedAt = "saved_at"
    }
}

private var supabaseClient: SupabaseClient?

private func requireSupabaseClient() throws -> SupabaseClient {
    if let supabaseClient {
        return supabaseClient
    }
    let address = supabaseURL()
    guard let url = URL(string: address),
        url.scheme != nil,
        url.host != nil,
        !supabaseAnonKey().isEmpty
    else {
        throw SupabaseError(
            message: "Missing Supabase keys. Add them to Config/Secrets.xcconfig.")
    }
    let client = SupabaseClient(supabaseURL: url, supabaseKey: supabaseAnonKey())
    supabaseClient = client
    return client
}

func supabaseSignedInEmail() -> String {
    (try? requireSupabaseClient().auth.currentUser?.email) ?? ""
}

func signInToSupabase(email: String, password: String) async throws -> String {
    let session = try await requireSupabaseClient().auth.signIn(
        email: email,
        password: password
    )
    return session.user.email ?? email
}

func signUpToSupabase(email: String, password: String) async throws -> String {
    let response = try await requireSupabaseClient().auth.signUp(
        email: email,
        password: password
    )
    return response.session?.user.email ?? ""
}

func signOutOfSupabase() async throws {
    let client = try requireSupabaseClient()
    try? await client.auth.signOut()
}

func fetchCloudSavedMovies() async throws -> [CloudSavedMovie] {
    let client = try requireSupabaseClient()
    let cloudMovies: [CloudSavedMovie] =
        try await client
        .from(supabaseSavedMoviesTable)
        .select()
        .order(supabaseSavedAtColumn, ascending: false)
        .execute()
        .value
    return cloudMovies
}

func uploadCloudSavedMovies(_ cloudMovies: [CloudSavedMovie]) async throws {
    guard !cloudMovies.isEmpty else { return }
    try await requireSupabaseClient()
        .from(supabaseSavedMoviesTable)
        .upsert(
            cloudMovies,
            onConflict: supabaseSavedMoviesConflictKey,
            returning: .minimal,
            ignoreDuplicates: true
        )
        .execute()
}

func removeCloudSavedMovie(movieId: Int) async throws {
    try await requireSupabaseClient()
        .from(supabaseSavedMoviesTable)
        .delete(returning: .minimal)
        .eq(supabaseMovieIdColumn, value: movieId)
        .execute()
}

func parseWishWithAI(_ wish: String) async throws -> MovieFilters {
    let client = try requireSupabaseClient()
    let options = FunctionInvokeOptions(body: MovieWishRequest(wish: wish))
    do {
        return try await client.functions.invoke(supabaseFunctionMovieFilters, options: options)
    } catch FunctionsError.httpError(let status, let data) {
        throw SupabaseError(message: functionErrorMessage(statusCode: status, data: data))
    }
}

func functionErrorMessage(statusCode: Int, data: Data) -> String {
    if let response = try? JSONDecoder().decode(FunctionErrorResponse.self, from: data),
        !response.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
        return response.message
    }
    return "AI search failed with status \(statusCode)."
}

let supabaseAccountService = AccountService(
    signedInEmail: supabaseSignedInEmail,
    signIn: signInToSupabase,
    signUp: signUpToSupabase,
    signOut: signOutOfSupabase
)

let supabaseSavedMoviesCloud = SavedMoviesCloud(
    fetchMovies: fetchCloudSavedMovies,
    uploadMovies: uploadCloudSavedMovies,
    removeMovie: removeCloudSavedMovie
)

private nonisolated struct FunctionErrorResponse: Decodable {
    let message: String
}
