import MapKit
import SwiftUI

enum CinemaMapPlacement: Equatable {
    case tab
    case sheet
}

struct CinemaMapView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: CinemaMapViewModel
    @State private var cameraPosition = MapCameraPosition.region(wroclawMapRegion)
    @State private var path: [Cinema] = []

    let findRoute: CinemaRouteFinder
    let placement: CinemaMapPlacement

    init(
        viewModel: CinemaMapViewModel,
        findRoute: @escaping CinemaRouteFinder,
        placement: CinemaMapPlacement
    ) {
        self._viewModel = State(initialValue: viewModel)
        self.findRoute = findRoute
        self.placement = placement
    }

    var body: some View {
        NavigationStack(path: $path) {
            mapScreen
                .toolbar { sheetToolbar }
                .navigationDestination(for: Cinema.self, destination: detailDestination)
                .task { await viewModel.locateUserIfNeeded() }
        }
    }

    private var mapScreen: some View {
        VStack(spacing: 0) {
            map
            locationUnavailableMessage
            cinemaList
        }
        .navigationTitle("Cinemas")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ToolbarContentBuilder
    private var sheetToolbar: some ToolbarContent {
        if placement == .sheet {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: dismissSheet)
            }
        }
    }

    @ViewBuilder
    private var locationUnavailableMessage: some View {
        if viewModel.isLocationUnavailable {
            Label(
                "Turn on location to see distances and routes.", systemImage: symbolNameLocationOff
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.vertical, spacingSmall)
        }
    }

    private var map: some View {
        Map(position: $cameraPosition, selection: selectedCinemaBinding) {
            mapAnnotations
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .containerRelativeFrame(.vertical) { height, _ in height * 0.45 }
        .onMapCameraChange { context in viewModel.visibleRegion = context.region }
    }

    @MapContentBuilder
    private var mapAnnotations: some MapContent {
        UserAnnotation()
        ForEach(viewModel.cinemas, content: cinemaMarker)
    }

    private func cinemaMarker(_ cinema: Cinema) -> some MapContent {
        Marker(cinema.name, systemImage: symbolNameCinema, coordinate: cinemaCoordinate(cinema))
            .tag(cinema.id)
    }

    private var selectedCinemaBinding: Binding<String?> {
        Binding(get: currentSelectedCinemaId, set: updateSelectedCinema)
    }

    private var cinemaList: some View {
        ScrollViewReader(content: cinemaListContent)
    }

    private func cinemaListContent(_ proxy: ScrollViewProxy) -> some View {
        List(viewModel.cinemas, rowContent: cinemaRow)
            .listStyle(.plain)
            .onChange(
                of: viewModel.selectedCinemaId,
                initial: false,
                selectionChangeHandler(proxy: proxy)
            )
    }

    private func cinemaRow(_ cinema: Cinema) -> some View {
        CinemaMapRow(
            cinema: cinema,
            distance: formattedDistance(cinema.distanceInMeters),
            isSelected: viewModel.selectedCinemaId == cinema.id,
            select: { selectCinemaFromRow(cinema) },
            showDetails: { path.append(cinema) }
        )
    }

    private func detailDestination(_ cinema: Cinema) -> some View {
        CinemaDetailView(
            viewModel: CinemaDetailViewModel(
                cinema: cinema,
                userLocation: viewModel.userLocation,
                findRoute: findRoute
            )
        )
    }

    private func currentSelectedCinemaId() -> String? {
        viewModel.selectedCinemaId.isEmpty ? nil : viewModel.selectedCinemaId
    }

    private func updateSelectedCinema(_ selectedId: String?) {
        if let selectedId {
            if viewModel.selectedCinemaId != selectedId {
                viewModel.toggleCinema(selectedId)
            }
        } else if !viewModel.selectedCinemaId.isEmpty {
            viewModel.toggleCinema(viewModel.selectedCinemaId)
        }
    }

    private func selectionChanged(_ cinemaId: String, proxy: ScrollViewProxy) {
        guard !cinemaId.isEmpty, containsCinema(viewModel.cinemas, cinemaId: cinemaId) else {
            return
        }
        withAnimation {
            proxy.scrollTo(cinemaId, anchor: .center)
        }
    }

    private func selectCinemaFromRow(_ cinema: Cinema) {
        viewModel.toggleCinema(cinema.id)
        guard viewModel.selectedCinemaId == cinema.id else { return }
        withAnimation {
            cameraPosition = .region(
                regionMoved(viewModel.visibleRegion, to: cinemaCoordinate(cinema)))
        }
    }

    private func selectionChangeHandler(proxy: ScrollViewProxy) -> (String, String) -> Void {
        { _, selectedId in selectionChanged(selectedId, proxy: proxy) }
    }

    private func dismissSheet() {
        dismiss()
    }
}

private struct CinemaMapRow: View {
    let cinema: Cinema
    let distance: String
    let isSelected: Bool
    let select: () -> Void
    let showDetails: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: spacingSmall) {
            Button(action: select, label: rowContent)
                .buttonStyle(.plain)
            Button(action: showDetails, label: detailLabel)
                .buttonStyle(.plain)
        }
        .listRowBackground(isSelected ? Color.accentColor.opacity(0.12) : nil)
    }

    private func rowContent() -> some View {
        VStack(alignment: .leading, spacing: spacingTiny) {
            Text(cinema.name)
                .font(.headline)
            Text(cinema.address)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            distanceLabel
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func detailLabel() -> some View {
        Image(systemName: symbolNameDetails)
            .frame(width: 44, height: 44)
    }

    @ViewBuilder
    private var distanceLabel: some View {
        if !distance.isEmpty {
            Text(distance)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
