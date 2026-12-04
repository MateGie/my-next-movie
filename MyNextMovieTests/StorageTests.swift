import Foundation
import SwiftData
import Testing

@testable import MyNextMovie

@MainActor
struct SavedMovieTests {
    @Test func toggleSavesThenRemoves() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        let now = Date(timeIntervalSince1970: 1)

        toggleSavedMovie(context, movie, now: now)
        #expect(isMovieSaved(context, movieId: movie.id))
        #expect(fetchSavedMovies(context, movieId: movie.id).count == 1)

        toggleSavedMovie(context, movie, now: now)
        #expect(!isMovieSaved(context, movieId: movie.id))
    }

    @Test func savedCopyKeepsEveryField() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 1))

        let savedMovies = try context.fetch(FetchDescriptor<SavedMovie>())
        #expect(moviesFromSaved(savedMovies) == [movie])
        #expect(movieFromSaved(savedMovies[0]) == movie)
        #expect(!savedMovies[0].isInCloud)
    }

    @Test func removingMovieTheAccountHasLeavesAMark() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        context.insert(SavedMovie(movie: movie, savedAt: .now, isInCloud: true))

        toggleSavedMovie(context, movie, now: .now)

        #expect(fetchSavedMovies(context, movieId: movie.id).isEmpty)
        #expect(fetchRemovedSavedMovies(context, movieId: movie.id).count == 1)
    }

    @Test func removingMovieOnlyOnDeviceLeavesNoMark() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]
        toggleSavedMovie(context, movie, now: .now)

        toggleSavedMovie(context, movie, now: .now)

        #expect(fetchSavedMovies(context, movieId: movie.id).isEmpty)
        #expect(fetchRemovedSavedMovies(context, movieId: movie.id).isEmpty)
    }

    @Test func clearRemovesMoviesAndMarks() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        context.insert(SavedMovie(movie: testMovies[0], savedAt: .now, isInCloud: true))
        context.insert(RemovedSavedMovie(movieId: testMovies[1].id))

        clearSavedMovies(context)

        #expect(try context.fetch(FetchDescriptor<SavedMovie>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<RemovedSavedMovie>()).isEmpty)
    }
}

@MainActor
struct SearchHistoryTests {
    @Test func newestSearchComesFirst() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let start = Date(timeIntervalSince1970: 0)

        recordSearch(context, query: "matrix", now: start.addingTimeInterval(60))
        recordSearch(context, query: "alien", now: start.addingTimeInterval(120))

        #expect(recentSearches(context).map(\.query) == ["alien", "matrix"])
    }

    @Test func repeatedSearchMovesToTop() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let start = Date(timeIntervalSince1970: 0)

        recordSearch(context, query: "matrix", now: start.addingTimeInterval(60))
        recordSearch(context, query: "alien", now: start.addingTimeInterval(120))
        recordSearch(context, query: "matrix", now: start.addingTimeInterval(180))

        #expect(recentSearches(context).map(\.query) == ["matrix", "alien"])
    }

    @Test func emptyAndSpacesAreNotRecorded() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 0)

        recordSearch(context, query: "", now: now)
        recordSearch(context, query: "   ", now: now)
        recordSearch(context, query: "  dune  ", now: now)

        #expect(recentSearches(context).map(\.query) == ["dune"])
    }

    @Test func keepsOnlyRecentSearches() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let start = Date(timeIntervalSince1970: 0)

        for minute in 0..<13 {
            recordSearch(
                context,
                query: "search \(minute)",
                now: start.addingTimeInterval(60 * Double(minute))
            )
        }

        let searches = recentSearches(context)
        let storedCount = try context.fetchCount(FetchDescriptor<SearchHistoryEntry>())
        #expect(storedCount == maxSearchHistoryCount)
        #expect(searches.count == maxSearchHistoryCount)
        #expect(searches.first?.query == "search 12")
    }

    @Test func clearRemovesEverything() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        recordSearch(context, query: "matrix", now: Date(timeIntervalSince1970: 0))

        clearSearchHistory(context)

        #expect(recentSearches(context).isEmpty)
    }
}

@MainActor
struct ResponseCacheTests {
    @Test func missingKeyGivesEmptyData() throws {
        let container = try makeTestContainer()
        #expect(cachedResponseData(container.mainContext, key: "missing").isEmpty)
    }

    @Test func storingAgainReplacesData() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let first = Data("first".utf8)
        let second = Data("second".utf8)

        storeCachedResponse(
            context, key: "popular", data: first, now: Date(timeIntervalSince1970: 100))
        storeCachedResponse(
            context, key: "popular", data: second, now: Date(timeIntervalSince1970: 200))

        #expect(cachedResponseData(context, key: "popular") == second)
        #expect(try context.fetchCount(FetchDescriptor<CachedResponse>()) == 1)
    }

    @Test func freshAnswerIsReturnedAndCached() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let freshData = Data(#"{"results":[]}"#.utf8)

        let result = try await fetchWithCacheFallback(context, key: "popular") {
            freshData
        }

        #expect(result == freshData)
        #expect(cachedResponseData(context, key: "popular") == freshData)
    }

    @Test func cachedAnswerIsReturnedWhenOffline() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cachedData = Data(#"{"cached":true}"#.utf8)
        storeCachedResponse(
            context, key: "popular", data: cachedData, now: Date(timeIntervalSince1970: 100))

        let result = try await fetchWithCacheFallback(context, key: "popular") {
            throw NoConnection()
        }

        #expect(result == cachedData)
    }

    @Test func errorIsRethrownWhenNothingCached() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        await #expect(throws: NoConnection.self) {
            try await fetchWithCacheFallback(context, key: "popular") {
                throw NoConnection()
            }
        }
    }
}

@MainActor
func makeTestContainer() throws -> ModelContainer {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    return try ModelContainer(
        for: Schema(storedModelTypes),
        configurations: [configuration]
    )
}
