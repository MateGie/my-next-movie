import Foundation
import SwiftData

let maxSearchHistoryCount = 10

func fetchSavedMovies(_ context: ModelContext, movieId: Int) -> [SavedMovie] {
    let descriptor = FetchDescriptor<SavedMovie>(
        predicate: #Predicate { $0.movieId == movieId }
    )
    return (try? context.fetch(descriptor)) ?? []
}

func fetchRemovedSavedMovies(_ context: ModelContext, movieId: Int) -> [RemovedSavedMovie] {
    let descriptor = FetchDescriptor<RemovedSavedMovie>(
        predicate: #Predicate { $0.movieId == movieId }
    )
    return (try? context.fetch(descriptor)) ?? []
}

func isMovieSaved(_ context: ModelContext, movieId: Int) -> Bool {
    !fetchSavedMovies(context, movieId: movieId).isEmpty
}

func toggleSavedMovie(_ context: ModelContext, _ movie: Movie, now: Date) {
    let savedCopies = fetchSavedMovies(context, movieId: movie.id)
    if savedCopies.isEmpty {
        for mark in fetchRemovedSavedMovies(context, movieId: movie.id) {
            context.delete(mark)
        }
        context.insert(SavedMovie(movie: movie, savedAt: now, isInCloud: false))
    } else {
        for savedCopy in savedCopies {
            let movieId = savedCopy.movieId
            let wasInCloud = savedCopy.isInCloud
            context.delete(savedCopy)
            if wasInCloud {
                markSavedMovieForRemoval(context, movieId: movieId)
            }
        }
    }
}

private func markSavedMovieForRemoval(_ context: ModelContext, movieId: Int) {
    guard fetchRemovedSavedMovies(context, movieId: movieId).isEmpty
    else {
        return
    }
    context.insert(RemovedSavedMovie(movieId: movieId))
}

func clearSavedMovies(_ context: ModelContext) {
    guard let savedMovies = try? context.fetch(FetchDescriptor<SavedMovie>()),
        let removalMarks = try? context.fetch(FetchDescriptor<RemovedSavedMovie>())
    else {
        return
    }
    for savedMovie in savedMovies {
        context.delete(savedMovie)
    }
    for removalMark in removalMarks {
        context.delete(removalMark)
    }
}

func movieFromSaved(_ savedMovie: SavedMovie) -> Movie {
    Movie(
        id: savedMovie.movieId,
        title: savedMovie.title,
        overview: savedMovie.overview,
        releaseDate: savedMovie.releaseDate,
        posterPath: savedMovie.posterPath,
        voteAverage: savedMovie.voteAverage,
        genreIds: savedMovie.genreIds
    )
}

func moviesFromSaved(_ savedMovies: [SavedMovie]) -> [Movie] {
    savedMovies.map(movieFromSaved)
}

func recordSearch(_ context: ModelContext, query: String, now: Date) {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    guard !trimmedQuery.isEmpty else { return }

    let descriptor = FetchDescriptor<SearchHistoryEntry>(
        predicate: #Predicate { $0.query == trimmedQuery }
    )
    if let existingEntry = try? context.fetch(descriptor).first {
        existingEntry.searchedAt = now
    } else {
        context.insert(SearchHistoryEntry(query: trimmedQuery, searchedAt: now))
    }
    removeOldSearches(context)
}

func recentSearches(_ context: ModelContext) -> [SearchHistoryEntry] {
    var descriptor = FetchDescriptor<SearchHistoryEntry>(
        sortBy: [SortDescriptor(\.searchedAt, order: .reverse)]
    )
    descriptor.fetchLimit = maxSearchHistoryCount
    return (try? context.fetch(descriptor)) ?? []
}

func clearSearchHistory(_ context: ModelContext) {
    guard let entries = try? context.fetch(FetchDescriptor<SearchHistoryEntry>()) else { return }
    for entry in entries {
        context.delete(entry)
    }
}

private func removeOldSearches(_ context: ModelContext) {
    let descriptor = FetchDescriptor<SearchHistoryEntry>(
        sortBy: [SortDescriptor(\.searchedAt, order: .reverse)]
    )
    guard let entries = try? context.fetch(descriptor) else { return }
    for entry in entries.dropFirst(maxSearchHistoryCount) {
        context.delete(entry)
    }
}

func storeCachedResponse(_ context: ModelContext, key: String, data: Data, now: Date) {
    let descriptor = FetchDescriptor<CachedResponse>(
        predicate: #Predicate { $0.key == key }
    )
    if let existingResponse = try? context.fetch(descriptor).first {
        existingResponse.data = data
        existingResponse.fetchedAt = now
    } else {
        context.insert(CachedResponse(key: key, data: data, fetchedAt: now))
    }
}

func cachedResponseData(_ context: ModelContext, key: String) -> Data {
    let descriptor = FetchDescriptor<CachedResponse>(
        predicate: #Predicate { $0.key == key }
    )
    return (try? context.fetch(descriptor).first?.data) ?? Data()
}

func fetchWithCacheFallback(
    _ context: ModelContext,
    key: String,
    fetch: () async throws -> Data
) async throws -> Data {
    do {
        let data = try await fetch()
        storeCachedResponse(context, key: key, data: data, now: .now)
        return data
    } catch {
        let cachedData = cachedResponseData(context, key: key)
        guard !cachedData.isEmpty else { throw error }
        return cachedData
    }
}
