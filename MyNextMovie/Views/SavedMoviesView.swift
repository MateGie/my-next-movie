import SwiftData
import SwiftUI

struct SavedMoviesView: View {
    @Query(sort: \SavedMovie.savedAt, order: .reverse) private var savedMovies: [SavedMovie]
    let loadDetails: MovieDetailsLoader

    var body: some View {
        NavigationStack { navigationContent }
    }

    private var navigationContent: some View {
        Group {
            if savedMovies.isEmpty {
                emptyState
            } else {
                MovieGrid(title: "Watch Later", movies: moviesFromSaved(savedMovies))
            }
        }
        .navigationTitle("Saved")
        .navigationDestination(for: Movie.self) { movie in
            MovieDetailView(movie: movie, loadDetails: loadDetails)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No saved movies",
            systemImage: symbolNameSaved,
            description: Text("Save a movie with the bookmark button on its details screen.")
        )
    }
}

struct SaveMovieButton: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var savedCopies: [SavedMovie]

    private let movie: Movie

    init(movie: Movie) {
        self.movie = movie
        let movieId = movie.id
        _savedCopies = Query(
            filter: #Predicate { savedMovie in savedMovie.movieId == movieId }
        )
    }

    var body: some View {
        Button {
            toggleSavedMovie(modelContext, movie, now: .now)
        } label: {
            Image(systemName: savedCopies.isEmpty ? symbolNameSaved : symbolNameSavedFilled)
        }
    }
}

#Preview {
    SavedMoviesView(loadDetails: fetchMovieDetails)
        .modelContainer(for: storedModelTypes, inMemory: true)
}
