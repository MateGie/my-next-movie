import Foundation

/// Movie details as TMDB returns them in one request,
/// with credits, videos, release dates, watch providers and recommendations appended.
nonisolated struct MovieDetails: Decodable {
    let id: Int
    let tagline: String
    let runtime: Int?
    let credits: Credits
    let videos: VideoList
    let releaseDates: ReleaseDateList
    let watchProviders: WatchProviderList
    let recommendations: TMDBMoviePage

    enum CodingKeys: String, CodingKey {
        case id
        case tagline
        case runtime
        case credits
        case videos
        case releaseDates
        case watchProviders = "watch/providers"
        case recommendations
    }
}

/// Cast and crew of the movie.
nonisolated struct Credits: Decodable {
    let cast: [CastMember]
    let crew: [CrewMember]
}

/// One actor of the movie.
nonisolated struct CastMember: Identifiable, Decodable {
    let id: Int
    let name: String
    let character: String
    let profilePath: String?
}

/// One person of the crew, e.g. the director.
nonisolated struct CrewMember: Decodable {
    let id: Int
    let name: String
    let job: String
}

/// Videos of the movie: trailers and clips.
nonisolated struct VideoList: Decodable {
    let results: [Video]
}

/// One video of the movie.
nonisolated struct Video: Decodable {
    let key: String
    let site: String
    let type: String
    let official: Bool
}

/// Release dates of the movie in every country TMDB knows.
nonisolated struct ReleaseDateList: Decodable {
    let results: [CountryReleaseDates]
}

/// Release dates in one country.
nonisolated struct CountryReleaseDates: Decodable {
    let countryCode: String
    let releaseDates: [ReleaseDate]

    enum CodingKeys: String, CodingKey {
        case countryCode = "iso31661"
        case releaseDates
    }
}

/// One release date with the age certification in that country.
nonisolated struct ReleaseDate: Decodable {
    let certification: String
    let releaseDate: String
    let type: Int
}

/// Streaming and other services of the movie, keyed by country code.
nonisolated struct WatchProviderList: Decodable {
    let results: [String: CountryWatchProviders]
}

/// Services of the movie in one country.
/// TMDB omits the lists it does not have, so they are optional.
nonisolated struct CountryWatchProviders: Decodable {
    let link: String
    let flatrate: [WatchProvider]?
    let rent: [WatchProvider]?
    let buy: [WatchProvider]?
}

/// One service that offers the movie, e.g. Amazon Prime Video.
nonisolated struct WatchProvider: Identifiable, Decodable {
    let providerId: Int
    let providerName: String
    let logoPath: String?
    var id: Int { return providerId }
}

/// Details with empty lists and no runtime.
/// The screen shows them while the real details load.
let emptyMovieDetails = MovieDetails(
    id: 0,
    tagline: "",
    runtime: nil,
    credits: Credits(cast: [], crew: []),
    videos: VideoList(results: []),
    releaseDates: ReleaseDateList(results: []),
    watchProviders: WatchProviderList(results: [:]),
    recommendations: TMDBMoviePage(results: [])
)

/// Services of a country TMDB has no data for.
let noWatchProviders = CountryWatchProviders(link: "", flatrate: nil, rent: nil, buy: nil)

/// Country of the phone settings, "PL" when the phone has none.
let watchRegionCode = Locale.current.region?.identifier ?? "PL"

/// 136 -> "2h 16m", 45 -> "45m", unknown or 0 -> "".
func formattedRuntime(_ details: MovieDetails) -> String {
    let runtime = details.runtime ?? 0
    if runtime <= 0 {
        return ""
    }
    let hours = runtime / 60
    let minutes = runtime % 60
    if hours == 0 {
        return "\(minutes)m"
    }
    return "\(hours)h \(minutes)m"
}

/// Names of the people whose job is "Director", each once, separated by ", ".
func directorNames(_ details: MovieDetails) -> String {
    var names: [String] = []
    for member in details.credits.crew {
        if member.job == directorJob && !names.contains(member.name) {
            names.append(member.name)
        }
    }
    return names.joined(separator: directorNameSeparator)
}

/// Age certification in the given country, "" when TMDB has none.
func ageCertification(_ details: MovieDetails, regionCode: String) -> String {
    for country in details.releaseDates.results {
        guard country.countryCode == regionCode else { continue }
        for releaseDate in country.releaseDates {
            if !releaseDate.certification.isEmpty {
                return releaseDate.certification
            }
        }
    }
    return ""
}

/// Key of the YouTube trailer: the official one, or the first non-official one.
func trailerKey(_ details: MovieDetails) -> String {
    var nonOfficialKey = ""
    for video in details.videos.results {
        guard video.site == trailerVideoSite && video.type == trailerVideoType else { continue }
        if video.official {
            return video.key
        }
        if nonOfficialKey.isEmpty {
            nonOfficialKey = video.key
        }
    }
    return nonOfficialKey
}

/// Trailer address on YouTube, nil when the movie has no trailer.
func trailerURL(_ details: MovieDetails) -> URL? {
    let key = trailerKey(details)
    if key.isEmpty {
        return nil
    }
    return URL(string: trailerURLPrefix + key)
}

/// Whether the movie has a trailer.
func hasTrailer(_ details: MovieDetails) -> Bool {
    return trailerKey(details) != ""
}

/// "1999 · ★ 8.2 · 2h 16m · 16", without the parts that are missing.
func movieFactsLine(_ movie: Movie, _ details: MovieDetails, regionCode: String) -> String {
    var parts: [String] = []
    let yearAndMovieRating = yearAndRating(movie)
    if !yearAndMovieRating.isEmpty {
        parts.append(yearAndMovieRating)
    }
    let runtime = formattedRuntime(details)
    if !runtime.isEmpty {
        parts.append(runtime)
    }
    let certification = ageCertification(details, regionCode: regionCode)
    if !certification.isEmpty {
        parts.append(certification)
    }
    return parts.joined(separator: textSeparator)
}

/// Services of the movie in the given country, `noWatchProviders` when TMDB has none.
func watchProviders(_ details: MovieDetails, regionCode: String) -> CountryWatchProviders {
    return details.watchProviders.results[regionCode] ?? noWatchProviders
}

/// Whether the movie is available in at least one service.
func hasWatchProviders(_ countryProviders: CountryWatchProviders) -> Bool {
    return countryProviders.flatrate?.isEmpty == false
        || countryProviders.rent?.isEmpty == false
        || countryProviders.buy?.isEmpty == false
}

/// Photo of the actor on the TMDB image server, nil when the actor has no photo.
func profileURL(_ castMember: CastMember) -> URL? {
    let path = castMember.profilePath ?? ""
    if path.isEmpty {
        return nil
    }
    return URL(string: tmdbProfileBaseURL + path)
}

/// Logo of the service on the TMDB image server, nil when the service has no logo.
func logoURL(_ provider: WatchProvider) -> URL? {
    let path = provider.logoPath ?? ""
    if path.isEmpty {
        return nil
    }
    return URL(string: tmdbLogoBaseURL + path)
}

let tmdbProfileBaseURL = "https://image.tmdb.org/t/p/w185"
private let tmdbLogoBaseURL = "https://image.tmdb.org/t/p/w92"
nonisolated let releaseTypeTheatricalLimited = 2
nonisolated let releaseTypeTheatrical = 3
nonisolated let typicalCinemaRunInDays = 42

private let directorJob = "Director"
private let directorNameSeparator = ", "
private let trailerVideoSite = "YouTube"
private let trailerVideoType = "Trailer"
private let trailerURLPrefix = "https://www.youtube.com/watch?v="
private let releaseDayFormat = Date.ISO8601FormatStyle().year().month().day()

func isInCinemas(_ details: MovieDetails, regionCode: String, today: Date) -> Bool {
    for country in details.releaseDates.results where country.countryCode == regionCode {
        if country.releaseDates.contains(where: {
            isRecentTheatricalRelease($0, today: today)
        }) {
            return true
        }
    }
    return false
}

private func isRecentTheatricalRelease(_ releaseDate: ReleaseDate, today: Date) -> Bool {
    let isTheatrical =
        releaseDate.type == releaseTypeTheatricalLimited
        || releaseDate.type == releaseTypeTheatrical
    let daysSinceRelease = daysSinceReleaseDay(releaseDate.releaseDate, today: today)
    return isTheatrical && (0...typicalCinemaRunInDays).contains(daysSinceRelease)
}

func daysSinceReleaseDay(_ releaseDate: String, today: Date) -> Int {
    let releaseDayString = String(releaseDate.prefix(10))
    guard releaseDayString.count == 10,
        let releaseDay = try? releaseDayFormat.parse(releaseDayString),
        let todayDay = try? releaseDayFormat.parse(releaseDayFormat.format(today))
    else {
        return -1
    }

    let elapsedSeconds = todayDay.timeIntervalSince(releaseDay)
    guard elapsedSeconds >= 0 else { return -1 }
    return Int(elapsedSeconds / 86_400)
}
