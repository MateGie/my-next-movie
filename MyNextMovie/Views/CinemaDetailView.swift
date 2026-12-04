import MapKit
import SwiftUI

struct CinemaDetailView: View {
    @State private var viewModel: CinemaDetailViewModel
    @State private var lookAroundScene: MKLookAroundScene?

    init(viewModel: CinemaDetailViewModel) {
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List {
            CinemaDetailMapSection(cinema: viewModel.cinema, route: viewModel.route)
            CinemaAddressSection(cinema: viewModel.cinema)
            CinemaRouteSection(viewModel: viewModel)
            CinemaContactSection(cinema: viewModel.cinema, travelMode: viewModel.travelMode)
            if let lookAroundScene {
                CinemaLookAroundSection(scene: lookAroundScene)
            }
        }
        .navigationTitle(viewModel.cinema.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: viewModel.travelMode) { await viewModel.loadRoute() }
        .task { lookAroundScene = await findLookAroundScene(viewModel.cinema) }
    }
}

private struct CinemaDetailMapSection: View {
    let cinema: Cinema
    let route: CinemaRoute

    var body: some View {
        Section { map }
    }

    private var map: some View {
        Map(
            initialPosition: .region(regionMoved(wroclawMapRegion, to: cinemaCoordinate(cinema))),
            interactionModes: []
        ) {
            mapContent
        }
        .frame(height: 230)
        .listRowInsets(EdgeInsets())
    }

    @MapContentBuilder
    private var mapContent: some MapContent {
        Marker(cinema.name, coordinate: cinemaCoordinate(cinema))
        if route.line.pointCount > 0 {
            MapPolyline(route.line)
                .stroke(.blue, lineWidth: 5)
        }
    }
}

private struct CinemaAddressSection: View {
    let cinema: Cinema

    var body: some View {
        Section {
            Label(cinema.address, systemImage: "mappin.and.ellipse")
            distanceLabel
        }
    }

    @ViewBuilder
    private var distanceLabel: some View {
        let distance = formattedDistance(cinema.distanceInMeters)
        if !distance.isEmpty {
            Label(distance, systemImage: "location")
        }
    }
}

private struct CinemaRouteSection: View {
    @Bindable var viewModel: CinemaDetailViewModel

    var body: some View {
        Section("Way There") {
            modePicker
            routeStatus
        }
    }

    private var modePicker: some View {
        Picker("Travel mode", selection: $viewModel.travelMode) {
            Label("Walk", systemImage: symbolNameWalking)
                .tag(TravelMode.walking)
            Label("Drive", systemImage: symbolNameDriving)
                .tag(TravelMode.driving)
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var routeStatus: some View {
        switch viewModel.routeState {
        case .idle:
            EmptyView()
        case .loading:
            ProgressView()
        case .loaded:
            Text(routeSummary(viewModel.route))
        case .failed:
            Text(viewModel.errorMessage)
                .foregroundStyle(.secondary)
        }
    }
}

private struct CinemaContactSection: View {
    let cinema: Cinema
    let travelMode: TravelMode

    var body: some View {
        Section {
            directionsButton
            phoneLink
            websiteLink
        }
    }

    private var directionsButton: some View {
        Button(action: openDirections) {
            Label("Directions in Maps", systemImage: symbolNameDirections)
        }
    }

    @ViewBuilder
    private var phoneLink: some View {
        if let url = phoneURL(cinema) {
            Link(destination: url) {
                Label(cinema.phoneNumber, systemImage: symbolNamePhone)
            }
        }
    }

    @ViewBuilder
    private var websiteLink: some View {
        if let url = websiteURL(cinema) {
            Link(destination: url) {
                Label("Cinema Website", systemImage: symbolNameWebsite)
            }
        }
    }

    private func openDirections() {
        openCinemaInMaps(cinema, travelMode: travelMode)
    }
}

private struct CinemaLookAroundSection: View {
    let scene: MKLookAroundScene

    var body: some View {
        Section("Look Around") {
            LookAroundPreview(initialScene: scene)
                .frame(height: 220)
        }
    }
}
