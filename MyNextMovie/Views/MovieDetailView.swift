import SwiftData
import SwiftUI

private let backdropHeight: CGFloat = 440
private let backdropBlurRadius: CGFloat = 40
private let posterWidthOnBackdrop: CGFloat = 200
private let posterShadowColor = Color.black.opacity(0.35)
private let posterShadowRadius: CGFloat = 20
private let posterShadowOffset: CGFloat = 10

struct MovieDetailView: View {
    let movie: Movie
    @State private var viewModel: MovieDetailViewModel
    @State private var isShowingCinemas = false

    init(movie: Movie, loadDetails: @escaping MovieDetailsLoader) {
        self.movie = movie
        self._viewModel = State(
            initialValue: MovieDetailViewModel(movieId: movie.id, loadDetails: loadDetails))
    }

    var body: some View {
        ScrollView { scrollContent }
            .ignoresSafeArea(edges: .top)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { SaveMovieButton(movie: movie) }
            .task { await viewModel.loadIfNeeded() }
            .sheet(isPresented: $isShowingCinemas, content: cinemasMap)
    }

    private var scrollContent: some View {
        VStack(alignment: .leading, spacing: spacingExtraLarge) {
            MovieBackdrop(movie: movie)
            MovieInfo(movie: movie, details: viewModel.details)
                .padding(.horizontal)
            if isInCinemas(viewModel.details, regionCode: watchRegionCode, today: .now) {
                cinemasCallout
            }
            detailContent
        }
        .padding(.bottom, spacingHuge)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
        case .loaded:
            MovieDetailSections(details: viewModel.details)
        case .failed:
            ErrorView(title: "Could not load details", message: viewModel.errorMessage) {
                Task { await viewModel.load() }
            }
        }
    }

    private var cinemasCallout: some View {
        NowInCinemasCallout(isPresented: $isShowingCinemas)
    }

    private func cinemasMap() -> some View {
        CinemaMapView(
            viewModel: CinemaMapViewModel(
                cinemas: wroclawCinemas,
                findUserLocation: findUserLocation,
                lastKnownLocation: lastKnownUserLocation
            ),
            findRoute: findMapKitRoute,
            placement: .sheet
        )
    }
}

private struct NowInCinemasCallout: View {
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Button("Now in Cinemas", systemImage: symbolNameCinema, action: showCinemas)
                .frame(maxWidth: .infinity, alignment: .leading)
                .buttonStyle(.borderedProminent)
            Text("See the cinemas near you. Showtimes are on each cinema's website.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
    }

    private func showCinemas() {
        isPresented = true
    }
}

/// The poster, sharp, on top of itself stretched to the screen width and blurred.
private struct MovieBackdrop: View {
    let movie: Movie

    var body: some View {
        GeometryReader { geometry in
            BlurredPoster(movie: movie, backdropSize: geometry.size)
        }
        .frame(height: backdropHeight)
        .clipped()
        .overlay { fadeToBackground }
        .overlay(alignment: .bottom) { sharpPoster }
    }

    private var fadeToBackground: some View {
        LinearGradient(
            colors: [.clear, Color(.systemBackground)],
            startPoint: .center,
            endPoint: .bottom
        )
    }

    private var sharpPoster: some View {
        PosterView(movie: movie)
            .frame(width: posterWidthOnBackdrop)
            .shadow(color: posterShadowColor, radius: posterShadowRadius, y: posterShadowOffset)
    }
}

private struct BlurredPoster: View {
    let movie: Movie
    let backdropSize: CGSize

    var body: some View {
        PosterView(movie: movie, cornerRadius: 0)
            .frame(width: backdropSize.width)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: backdropSize.width, height: backdropSize.height)
            .blur(radius: backdropBlurRadius, opaque: true)
    }
}

/// Title, year and rating, genres and overview under the backdrop.
private struct MovieInfo: View {
    let movie: Movie
    let details: MovieDetails

    var body: some View {
        VStack(alignment: .leading, spacing: spacingLarge) {
            titleAndFacts
            GenreRow(genreIds: knownGenreIds(movie))
            overview
            directorInfo
        }
    }

    private var titleAndFacts: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text(movie.title)
                .font(.system(.largeTitle, design: .serif, weight: .bold))
            tagline
            Text(movieFactsLine(movie, details, regionCode: watchRegionCode))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var tagline: some View {
        if !details.tagline.isEmpty {
            Text(details.tagline)
                .font(.subheadline)
                .italic()
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text("Overview")
                .font(.headline)
            Text(movie.overview)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var directorInfo: some View {
        let directors = directorNames(details)
        if !directors.isEmpty {
            Text("Directed by \(directors)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

/// Genre chips in one row that scrolls sideways when they do not fit.
private struct GenreRow: View {
    let genreIds: [Int]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { chips }
            .scrollClipDisabled()
    }

    private var chips: some View {
        HStack(spacing: spacingSmall) {
            ForEach(genreIds, id: \.self) { genreId in
                GenreChip(genreId: genreId)
            }
        }
    }
}

#Preview {
    PopularMoviesPreview { movies in
        NavigationStack {
            MovieDetailView(movie: movies[0], loadDetails: fetchMovieDetails)
        }
    }
    .modelContainer(for: storedModelTypes, inMemory: true)
}
