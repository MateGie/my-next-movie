import Foundation
import SwiftData
import Testing

@testable import MyNextMovie

@MainActor
struct SavedMoviesSyncTests {
    @Test func movieSavedOnDeviceGoesToAccount() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let movie = testMovies[0]
        toggleSavedMovie(context, movie, now: testDate(1))

        try await syncSavedMovies(context, cloud: cloud.service())

        #expect(cloud.movies.map(\.id) == [movie.id])
        #expect(fetchSavedMovies(context, movieId: movie.id).first?.isInCloud == true)
    }

    @Test func movieIsSentOnlyOnce() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        toggleSavedMovie(context, testMovies[0], now: testDate(1))

        try await syncSavedMovies(context, cloud: cloud.service())
        try await syncSavedMovies(context, cloud: cloud.service())

        #expect(cloud.uploadCount == 1)
    }

    @Test func movieFromAccountComesToDevice() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud(movies: [cloudMovie(testMovies[0], savedAt: testDate(1))])

        try await syncSavedMovies(context, cloud: cloud.service())

        let savedMovie = try #require(
            context.fetch(FetchDescriptor<SavedMovie>()).first
        )
        #expect(movieFromSaved(savedMovie) == testMovies[0])
        #expect(savedMovie.savedAt == testDate(1))
        #expect(savedMovie.isInCloud)
    }

    @Test func deviceAndAccountListsAreMerged() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let deviceMovie = testMovies[0]
        let accountMovie = testMovies[1]
        let cloud = TestCloud(movies: [cloudMovie(accountMovie, savedAt: testDate(2))])
        toggleSavedMovie(context, deviceMovie, now: testDate(1))

        try await syncSavedMovies(context, cloud: cloud.service())

        let deviceIds = Set(try context.fetch(FetchDescriptor<SavedMovie>()).map(\.movieId))
        #expect(deviceIds == Set([deviceMovie.id, accountMovie.id]))
        #expect(Set(cloud.movies.map(\.id)) == deviceIds)
    }

    @Test func movieRemovedOnDeviceIsRemovedFromAccount() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        let cloud = TestCloud(movies: [cloudMovie(movie, savedAt: testDate(1))])
        context.insert(SavedMovie(movie: movie, savedAt: testDate(1), isInCloud: true))
        toggleSavedMovie(context, movie, now: testDate(2))

        try await syncSavedMovies(context, cloud: cloud.service())

        #expect(cloud.movies.isEmpty)
        #expect(fetchRemovedSavedMovies(context, movieId: movie.id).isEmpty)
    }

    @Test func movieRemovedOnAnotherDeviceIsRemovedHere() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        context.insert(SavedMovie(movie: movie, savedAt: testDate(1), isInCloud: true))

        try await syncSavedMovies(context, cloud: TestCloud().service())

        #expect(fetchSavedMovies(context, movieId: movie.id).isEmpty)
    }

    @Test func changesMadeOfflineAreSentWithTheNextSync() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let removedMovie = testMovies[0]
        let addedMovie = testMovies[1]
        let cloud = TestCloud(movies: [cloudMovie(removedMovie, savedAt: testDate(1))])
        context.insert(
            SavedMovie(movie: removedMovie, savedAt: testDate(1), isInCloud: true)
        )
        toggleSavedMovie(context, removedMovie, now: testDate(2))
        toggleSavedMovie(context, addedMovie, now: testDate(3))
        cloud.isOffline = true

        await #expect(throws: NoConnection.self) {
            try await syncSavedMovies(context, cloud: cloud.service())
        }

        #expect(Set(cloud.movies.map(\.id)) == Set([removedMovie.id]))
        #expect(fetchRemovedSavedMovies(context, movieId: removedMovie.id).count == 1)
        #expect(fetchSavedMovies(context, movieId: addedMovie.id).first?.isInCloud == false)

        cloud.isOffline = false
        try await syncSavedMovies(context, cloud: cloud.service())

        #expect(Set(cloud.movies.map(\.id)) == Set([addedMovie.id]))
        #expect(fetchRemovedSavedMovies(context, movieId: removedMovie.id).isEmpty)
        #expect(fetchSavedMovies(context, movieId: addedMovie.id).first?.isInCloud == true)
    }

    @Test func movieRemovedAndSavedAgainOfflineStays() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        let cloud = TestCloud(movies: [cloudMovie(movie, savedAt: testDate(1))])
        context.insert(SavedMovie(movie: movie, savedAt: testDate(1), isInCloud: true))
        toggleSavedMovie(context, movie, now: testDate(2))
        toggleSavedMovie(context, movie, now: testDate(3))

        #expect(fetchRemovedSavedMovies(context, movieId: movie.id).isEmpty)
        cloud.isOffline = true
        await #expect(throws: NoConnection.self) {
            try await syncSavedMovies(context, cloud: cloud.service())
        }
        #expect(fetchSavedMovies(context, movieId: movie.id).first?.savedAt == testDate(3))

        cloud.isOffline = false
        try await syncSavedMovies(context, cloud: cloud.service())

        #expect(cloud.movies.first?.savedAt == testDate(3))
        #expect(fetchSavedMovies(context, movieId: movie.id).first?.isInCloud == true)
    }
}

@MainActor
struct CloudSavedMovieTests {
    @Test func encodesColumnNamesInSnakeCase() throws {
        let movie = cloudMovie(testMovies[0], savedAt: testDate(1))
        let data = try JSONEncoder().encode(movie)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(json["release_date"] as? String == testMovies[0].releaseDate)
        #expect(json["poster_path"] as? String == testMovies[0].posterPath)
        #expect(json["vote_average"] as? Double == testMovies[0].voteAverage)
        #expect(json["genre_ids"] as? [Int] == testMovies[0].genreIds)
        #expect(json["saved_at"] != nil)
    }

    @Test func cloudCopyKeepsEveryMovieField() throws {
        let movie = testMovies[0]
        let savedMovie = SavedMovie(movie: movie, savedAt: testDate(1), isInCloud: false)

        #expect(movieFromCloud(cloudMovieFromSaved(savedMovie)) == movie)
    }
}

@MainActor
private final class TestCloud {
    var movies: [CloudSavedMovie]
    var isOffline = false
    var uploadCount = 0

    init(movies: [CloudSavedMovie] = []) {
        self.movies = movies
    }

    func service() -> SavedMoviesCloud {
        SavedMoviesCloud(
            fetchMovies: fetchMovies,
            uploadMovies: uploadMovies,
            removeMovie: removeMovie
        )
    }

    private func fetchMovies() async throws -> [CloudSavedMovie] {
        guard !isOffline else { throw NoConnection() }
        return movies.sorted { $0.savedAt > $1.savedAt }
    }

    private func uploadMovies(_ cloudMovies: [CloudSavedMovie]) async throws {
        guard !isOffline else { throw NoConnection() }
        uploadCount += 1
        for movie in cloudMovies where !movies.contains(where: { $0.id == movie.id }) {
            movies.append(movie)
        }
    }

    private func removeMovie(_ movieId: Int) async throws {
        guard !isOffline else { throw NoConnection() }
        movies.removeAll { $0.id == movieId }
    }
}

private func cloudMovie(_ movie: Movie, savedAt: Date) -> CloudSavedMovie {
    CloudSavedMovie(
        id: movie.id,
        title: movie.title,
        overview: movie.overview,
        releaseDate: movie.releaseDate,
        posterPath: movie.posterPath,
        voteAverage: movie.voteAverage,
        genreIds: movie.genreIds,
        savedAt: savedAt
    )
}

private func testDate(_ seconds: TimeInterval) -> Date {
    Date(timeIntervalSince1970: seconds)
}
