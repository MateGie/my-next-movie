import SwiftUI

/// Sections under the movie overview: trailer, cast, services and recommendations.
struct MovieDetailSections: View {
    let details: MovieDetails

    var body: some View {
        VStack(alignment: .leading, spacing: spacingExtraLarge) { availableSections }
            .padding(.horizontal)
    }

    @ViewBuilder
    private var availableSections: some View {
        trailerSection
        if !details.credits.cast.isEmpty {
            castSection
        }
        let countryProviders = watchProviders(details, regionCode: watchRegionCode)
        if hasWatchProviders(countryProviders) {
            whereToWatchSection(countryProviders)
        }
        if !details.recommendations.results.isEmpty {
            moreLikeThisSection
        }
    }

    @ViewBuilder
    private var trailerSection: some View {
        if let trailer = trailerURL(details) {
            Link(destination: trailer) { trailerLabel }
                .buttonStyle(.borderedProminent)
        }
    }

    private var trailerLabel: some View {
        Label("Watch Trailer", systemImage: "play.rectangle.fill")
            .font(.body.weight(.semibold))
    }

    /// Up to 15 cast members in a row that scrolls sideways.
    private var castSection: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text("Cast")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) { cast }
                .scrollClipDisabled()
        }
    }

    private var cast: some View {
        HStack(alignment: .top, spacing: spacingLarge) {
            ForEach(Array(details.credits.cast.prefix(castMemberLimit))) { castMember in
                CastMemberView(castMember: castMember)
            }
        }
    }

    /// Services of the home country, grouped into "Stream", "Rent" and "Buy".
    private func whereToWatchSection(_ countryProviders: CountryWatchProviders) -> some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text("Where to Watch")
                .font(.headline)
            providerGroups(countryProviders)
            Text(watchProvidersAttribution)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private func providerGroups(_ countryProviders: CountryWatchProviders) -> some View {
        if let flatrate = countryProviders.flatrate, !flatrate.isEmpty {
            ServiceProviderRow(title: "Stream", providers: flatrate)
        }
        if let rent = countryProviders.rent, !rent.isEmpty {
            ServiceProviderRow(title: "Rent", providers: rent)
        }
        if let buy = countryProviders.buy, !buy.isEmpty {
            ServiceProviderRow(title: "Buy", providers: buy)
        }
    }

    private var moreLikeThisSection: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text("More Like This")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) { recommendations }
                .scrollClipDisabled()
        }
    }

    /// Recommended movies as cards; tapping one opens its details.
    private var recommendations: some View {
        HStack(spacing: spacingLarge) {
            ForEach(details.recommendations.results) { recommendedMovie in
                RecommendationCard(movie: recommendedMovie)
            }
        }
    }
}

/// One cast member: a round photo and the name with the character under it.
private struct CastMemberView: View {
    let castMember: CastMember

    var body: some View {
        VStack(spacing: spacingTiny) {
            photo
            labels
        }
    }

    private var labels: some View {
        VStack(spacing: 0) {
            Text(castMember.name)
                .font(.caption.weight(.semibold))
                .lineLimit(castMemberNameMaxLines)
            Text(castMember.character)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(castMemberNameMaxLines)
        }
        .frame(width: castMemberWidth)
    }

    @ViewBuilder
    private var photo: some View {
        if let photoURL = profileURL(castMember) {
            AsyncImage(url: photoURL) { loadedImage in
                loadedImage.resizable().scaledToFill()
            } placeholder: {
                Color(.systemGray5)
            }
            .frame(width: castMemberWidth, height: castMemberWidth)
            .clipShape(Circle())
        } else {
            Image(systemName: "person.fill")
                .font(.system(size: castMemberWidth / 3))
                .foregroundStyle(.secondary)
                .frame(width: castMemberWidth, height: castMemberWidth)
                .background(Color(.systemGray5), in: Circle())
        }
    }
}

/// One service: a small logo and the name under it.
private struct ServiceBadgeView: View {
    let provider: WatchProvider

    var body: some View {
        VStack(spacing: spacingTiny) {
            logo
            Text(provider.providerName)
                .font(.caption)
                .lineLimit(castMemberNameMaxLines)
        }
        .frame(width: serviceBadgeWidth)
    }

    @ViewBuilder
    private var logo: some View {
        if let logoURL = logoURL(provider) {
            AsyncImage(url: logoURL) { loadedImage in
                loadedImage.resizable().scaledToFit()
            } placeholder: {
                Color(.systemGray5)
            }
            .frame(width: serviceBadgeWidth / 2, height: serviceBadgeWidth / 2)
            .clipShape(RoundedRectangle(cornerRadius: thumbnailCornerRadius))
        } else {
            logoPlaceholder
        }
    }

    private var logoPlaceholder: some View {
        Image(systemName: "app")
            .foregroundStyle(.secondary)
            .frame(width: serviceBadgeWidth / 2, height: serviceBadgeWidth / 2)
            .background(
                Color(.systemGray5), in: RoundedRectangle(cornerRadius: thumbnailCornerRadius))
    }
}

private struct ServiceProviderRow: View {
    let title: String
    let providers: [WatchProvider]

    var body: some View {
        VStack(alignment: .leading, spacing: spacingTiny) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            providerList
        }
    }

    private var providerList: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            providerBadges
        }
        .scrollClipDisabled()
    }

    private var providerBadges: some View {
        HStack(alignment: .top, spacing: spacingSmall) {
            ForEach(providers) { provider in
                ServiceBadgeView(provider: provider)
            }
        }
    }
}

private struct RecommendationCard: View {
    let movie: Movie

    var body: some View {
        NavigationLink(value: movie) { card }
            .buttonStyle(.plain)
    }

    private var card: some View {
        MovieCardView(movie: movie)
            .frame(width: recommendationCardWidth)
    }
}

private let castMemberLimit = 15
private let recommendationCardWidth: CGFloat = 150
private let castMemberWidth: CGFloat = 72
private let castMemberNameMaxLines = 2
private let serviceBadgeWidth: CGFloat = 64
private let watchProvidersAttribution = "Streaming data from JustWatch"
