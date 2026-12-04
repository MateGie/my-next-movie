import Foundation

@testable import MyNextMovie

@MainActor
let testMovies: [Movie] = [
    Movie(
        id: 603,
        title: "The Matrix",
        overview: "A hacker named Neo learns that the world he lives in is a simulation.",
        releaseDate: "1999-03-31",
        posterPath: "/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg",
        voteAverage: 8.2,
        genreIds: [genreIdAction, genreIdScienceFiction]
    ),
    Movie(
        id: 27205,
        title: "Inception",
        overview: "A thief who steals secrets from dreams is asked to plant an idea instead.",
        releaseDate: "2010-07-15",
        posterPath: "/oYuLEt3zVCKq57qu2F8dT7NIa6f.jpg",
        voteAverage: 8.4,
        genreIds: [genreIdAction, genreIdScienceFiction, genreIdAdventure]
    ),
    Movie(
        id: 157336,
        title: "Interstellar",
        overview:
            "A team of astronauts travels through a wormhole to find a new home for humanity.",
        releaseDate: "2014-11-05",
        posterPath: "/gEU2QniE6E77NI6lCU6MxlNBvIx.jpg",
        voteAverage: 8.4,
        genreIds: [genreIdAdventure, genreIdDrama, genreIdScienceFiction]
    ),
    Movie(
        id: 680,
        title: "Pulp Fiction",
        overview: "Several intertwined stories from the Los Angeles criminal underworld.",
        releaseDate: "1994-09-10",
        posterPath: "/d5iIlFn5s0ImszYzBPb8JPIfbXD.jpg",
        voteAverage: 8.5,
        genreIds: [genreIdThriller, genreIdCrime]
    ),
    Movie(
        id: 129,
        title: "Spirited Away",
        overview: "Ten-year-old Chihiro wanders into a world of spirits and must save her parents.",
        releaseDate: "2001-07-20",
        posterPath: "/39wmItIWsg5sZMyRUHLkWBcuVCM.jpg",
        voteAverage: 8.5,
        genreIds: [genreIdAnimation, genreIdFamily, genreIdFantasy]
    ),
    Movie(
        id: 546554,
        title: "Knives Out",
        overview: "A detective investigates the death of a wealthy novelist.",
        releaseDate: "2019-11-27",
        posterPath: "/pThyQovXQrw2m0s9x82twj48Jq4.jpg",
        voteAverage: 7.8,
        genreIds: [genreIdComedy, genreIdCrime, genreIdMystery]
    ),
    Movie(
        id: 597,
        title: "Titanic",
        overview: "A young couple fall in love aboard the ill-fated RMS Titanic.",
        releaseDate: "1997-11-18",
        posterPath: "/9xjZS2rlVxm8SFx8kPC3aIGCOYQ.jpg",
        voteAverage: 7.9,
        genreIds: [genreIdDrama, genreIdRomance]
    ),
]

private let matrixCast = [
    CastMember(
        id: 6384,
        name: "Keanu Reeves",
        character: "Neo",
        profilePath: "/8RZL.jpg"
    )
]

private let matrixCrew = [
    CrewMember(id: 9340, name: "Lana Wachowski", job: "Director"),
    CrewMember(id: 9340, name: "Lana Wachowski", job: "Director"),
    CrewMember(id: 9341, name: "Lilly Wachowski", job: "Director"),
]

private let matrixVideos = [
    Video(key: "unofficial", site: "YouTube", type: "Trailer", official: false),
    Video(key: "official", site: "YouTube", type: "Trailer", official: true),
]

private let matrixReleaseDates = ReleaseDateList(results: [
    CountryReleaseDates(
        countryCode: "PL",
        releaseDates: [
            ReleaseDate(
                certification: "",
                releaseDate: "1999-03-31T00:00:00.000Z",
                type: releaseTypeTheatrical
            ),
            ReleaseDate(
                certification: "16",
                releaseDate: "1999-03-31T00:00:00.000Z",
                type: releaseTypeTheatrical
            ),
        ])
])

private let matrixStreamingProviders = [
    WatchProvider(providerId: 119, providerName: "Amazon Prime Video", logoPath: "/gMZd.png")
]

private let matrixRentalProviders = [
    WatchProvider(providerId: 2, providerName: "Apple TV", logoPath: nil)
]

private let matrixProviders = CountryWatchProviders(
    link: "https://www.themoviedb.org/movie/603-the-matrix/watch",
    flatrate: matrixStreamingProviders,
    rent: matrixRentalProviders,
    buy: nil
)

private let matrixWatchProviders = WatchProviderList(results: ["PL": matrixProviders])

@MainActor
let testMovieDetails = MovieDetails(
    id: 603,
    tagline: "Believe the unbelievable.",
    runtime: 136,
    credits: Credits(cast: matrixCast, crew: matrixCrew),
    videos: VideoList(results: matrixVideos),
    releaseDates: matrixReleaseDates,
    watchProviders: matrixWatchProviders,
    recommendations: TMDBMoviePage(results: Array(testMovies.dropFirst()))
)
