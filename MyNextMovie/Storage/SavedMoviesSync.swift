import Foundation
import SwiftData

func syncSavedMovies(_ context: ModelContext, cloud: SavedMoviesCloud) async throws {
    try await syncRemovedMovies(context, cloud: cloud)
    try await mergeCloudMovies(context, cloud: cloud)
    try await uploadLocalMovies(context, cloud: cloud)
}

func cloudMovieFromSaved(_ savedMovie: SavedMovie) -> CloudSavedMovie {
    CloudSavedMovie(
        id: savedMovie.movieId,
        title: savedMovie.title,
        overview: savedMovie.overview,
        releaseDate: savedMovie.releaseDate,
        posterPath: savedMovie.posterPath,
        voteAverage: savedMovie.voteAverage,
        genreIds: savedMovie.genreIds,
        savedAt: savedMovie.savedAt
    )
}

func movieFromCloud(_ cloudMovie: CloudSavedMovie) -> Movie {
    Movie(
        id: cloudMovie.id,
        title: cloudMovie.title,
        overview: cloudMovie.overview,
        releaseDate: cloudMovie.releaseDate,
        posterPath: cloudMovie.posterPath,
        voteAverage: cloudMovie.voteAverage,
        genreIds: cloudMovie.genreIds
    )
}

private func syncRemovedMovies(_ context: ModelContext, cloud: SavedMoviesCloud) async throws {
    let movieIds = try removedMovieIds(context)
    for movieId in movieIds {
        try await cloud.removeMovie(movieId)
        let currentMarks = try context.fetch(
            FetchDescriptor<RemovedSavedMovie>(
                predicate: #Predicate { $0.movieId == movieId }
            )
        )
        for mark in currentMarks {
            context.delete(mark)
        }
    }
}

private func mergeCloudMovies(_ context: ModelContext, cloud: SavedMoviesCloud) async throws {
    let fetchedCloudMovies = try await cloud.fetchMovies()
    var cloudMovies = Dictionary(uniqueKeysWithValues: fetchedCloudMovies.map { ($0.id, $0) })
    let replacementIds = try replacementMovieIds(context, cloudMovieIds: Set(cloudMovies.keys))

    for movieId in replacementIds {
        try await cloud.removeMovie(movieId)
        cloudMovies.removeValue(forKey: movieId)
    }

    let removedIds = Set(try context.fetch(FetchDescriptor<RemovedSavedMovie>()).map(\.movieId))
    let currentMovies = try context.fetch(FetchDescriptor<SavedMovie>())
    let currentIds = Set(currentMovies.map(\.movieId))

    for savedMovie in currentMovies {
        guard !removedIds.contains(savedMovie.movieId) else { continue }
        if cloudMovies[savedMovie.movieId] != nil {
            savedMovie.isInCloud = true
        } else if savedMovie.isInCloud {
            context.delete(savedMovie)
        }
    }

    for cloudMovie in cloudMovies.values where !removedIds.contains(cloudMovie.id) {
        guard !currentIds.contains(cloudMovie.id) else { continue }
        context.insert(
            SavedMovie(
                movie: movieFromCloud(cloudMovie),
                savedAt: cloudMovie.savedAt,
                isInCloud: true
            )
        )
    }
}

private func uploadLocalMovies(_ context: ModelContext, cloud: SavedMoviesCloud) async throws {
    let pendingUpload = try pendingMovieUpload(context)
    guard !pendingUpload.movieIds.isEmpty else { return }
    try await cloud.uploadMovies(pendingUpload.cloudMovies)
    try markUploadedMovies(context, movieIds: pendingUpload.movieIds)
}

private func removedMovieIds(_ context: ModelContext) throws -> [Int] {
    try context.fetch(FetchDescriptor<RemovedSavedMovie>()).map(\.movieId)
}

private func replacementMovieIds(_ context: ModelContext, cloudMovieIds: Set<Int>) throws -> [Int] {
    try context.fetch(FetchDescriptor<SavedMovie>())
        .filter { !$0.isInCloud && cloudMovieIds.contains($0.movieId) }
        .map(\.movieId)
}

private func pendingMovieUpload(
    _ context: ModelContext
) throws -> (movieIds: [Int], cloudMovies: [CloudSavedMovie]) {
    let pendingMovies = try context.fetch(
        FetchDescriptor<SavedMovie>(
            predicate: #Predicate { $0.isInCloud == false }
        )
    )
    return (
        pendingMovies.map(\.movieId),
        pendingMovies.map(cloudMovieFromSaved)
    )
}

private func markUploadedMovies(_ context: ModelContext, movieIds: [Int]) throws {
    for movieId in movieIds {
        let savedMovies = try context.fetch(
            FetchDescriptor<SavedMovie>(
                predicate: #Predicate { $0.movieId == movieId }
            )
        )
        if let savedMovie = savedMovies.first {
            savedMovie.isInCloud = true
        } else {
            try insertRemovalMarkIfNeeded(context, movieId: movieId)
        }
    }
}

private func insertRemovalMarkIfNeeded(_ context: ModelContext, movieId: Int) throws {
    let marks = try context.fetch(
        FetchDescriptor<RemovedSavedMovie>(
            predicate: #Predicate { $0.movieId == movieId }
        )
    )
    guard marks.isEmpty else { return }
    context.insert(RemovedSavedMovie(movieId: movieId))
}
