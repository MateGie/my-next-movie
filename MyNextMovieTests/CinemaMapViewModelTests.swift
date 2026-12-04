import MapKit
import Testing

@testable import MyNextMovie

@MainActor
struct CinemaMapViewModelTests {
    @Test func showsCinemasAtOnceByName() {
        let viewModel = makeMapViewModel()
        #expect(
            namesOf(viewModel.cinemas) == [
                "DCF",
                "Helios Magnolia",
                "Kino Nowe Horyzonty",
                "Multikino Pasaż Grunwaldzki",
            ])
    }

    @Test func sortsByDistanceOnceUserIsFound() async {
        let viewModel = makeMapViewModel(findUserLocation: { testUserLocation })
        await viewModel.locateUser()
        #expect(
            namesOf(viewModel.cinemas) == [
                "DCF",
                "Kino Nowe Horyzonty",
                "Multikino Pasaż Grunwaldzki",
                "Helios Magnolia",
            ])
    }

    @Test func lastKnownLocationIsUsedWhenNoFreshOneComes() async {
        let viewModel = makeMapViewModel(
            findUserLocation: { fallbackUserLocation },
            lastKnownLocation: { testUserLocation }
        )
        await viewModel.locateUser()
        #expect(viewModel.userLocation == testUserLocation)
        #expect(viewModel.cinemas.first?.id == testCinemaDCF.id)
    }

    @Test func freshLocationReplacesLastKnownOne() async {
        let heliosLocation = UserLocation(
            latitude: testCinemaHelios.latitude,
            longitude: testCinemaHelios.longitude,
            isKnown: true
        )
        let viewModel = makeMapViewModel(
            findUserLocation: { heliosLocation },
            lastKnownLocation: { testUserLocation }
        )
        await viewModel.locateUser()
        #expect(viewModel.userLocation == heliosLocation)
        #expect(viewModel.cinemas.first?.id == testCinemaHelios.id)
    }

    @Test func saysWhenLocationIsUnavailable() async {
        let viewModel = makeMapViewModel()
        #expect(!viewModel.isLocationUnavailable)
        await viewModel.locateUser()
        #expect(viewModel.isLocationUnavailable)
    }

    @Test func asksForLocationOnlyOnce() async {
        var requestCount = 0
        let viewModel = makeMapViewModel(findUserLocation: {
            requestCount += 1
            return fallbackUserLocation
        })
        await viewModel.locateUserIfNeeded()
        await viewModel.locateUserIfNeeded()
        #expect(requestCount == 1)
    }

    @Test func togglesSelection() {
        let viewModel = makeMapViewModel()
        viewModel.toggleCinema(testCinemaDCF.id)
        #expect(viewModel.selectedCinemaId == testCinemaDCF.id)
        viewModel.toggleCinema(testCinemaDCF.id)
        #expect(viewModel.selectedCinemaId == noCinemaSelected)
        viewModel.toggleCinema("missing")
        #expect(viewModel.selectedCinemaId == noCinemaSelected)
    }
}

@MainActor
struct CinemaDetailViewModelTests {
    @Test func findsNoRouteWithoutLocation() async {
        var requestCount = 0
        let viewModel = CinemaDetailViewModel(
            cinema: testCinemaDCF,
            userLocation: fallbackUserLocation,
            findRoute: { _, _, _ in
                requestCount += 1
                return noRoute
            }
        )
        await viewModel.loadRoute()
        #expect(requestCount == 0)
        #expect(viewModel.routeState == .idle)
    }

    @Test func findsRouteForSelectedTravelMode() async {
        var foundMode = TravelMode.walking
        let route = sampleCinemaRoute()
        let viewModel = CinemaDetailViewModel(
            cinema: testCinemaDCF,
            userLocation: testUserLocation,
            findRoute: { _, _, mode in
                foundMode = mode
                return route
            }
        )
        viewModel.travelMode = .driving
        await viewModel.loadRoute()
        #expect(foundMode == .driving)
        #expect(viewModel.routeState == .loaded)
        #expect(viewModel.route.distanceInMeters == route.distanceInMeters)
    }

    @Test func showsErrorWhenRouteFails() async {
        let viewModel = CinemaDetailViewModel(
            cinema: testCinemaDCF,
            userLocation: testUserLocation,
            findRoute: { _, _, _ in throw NoRouteFound() }
        )
        await viewModel.loadRoute()
        #expect(viewModel.routeState == .failed)
        #expect(viewModel.errorMessage == "Maps found no way to this cinema.")
    }

    @Test func routeSummaryHasTimeAndDistance() {
        #expect(routeSummary(sampleCinemaRoute()) == "12 min · 950 m")
    }
}

@MainActor
private func makeMapViewModel(
    findUserLocation: @escaping UserLocationFinder = { fallbackUserLocation },
    lastKnownLocation: @escaping LastKnownLocationReader = { fallbackUserLocation }
) -> CinemaMapViewModel {
    CinemaMapViewModel(
        cinemas: testCinemas,
        findUserLocation: findUserLocation,
        lastKnownLocation: lastKnownLocation
    )
}

@MainActor
private func sampleCinemaRoute() -> CinemaRoute {
    let coordinates = [
        CLLocationCoordinate2D(
            latitude: testUserLocation.latitude, longitude: testUserLocation.longitude),
        cinemaCoordinate(testCinemaDCF),
    ]
    return CinemaRoute(
        line: MKPolyline(coordinates: coordinates, count: coordinates.count),
        distanceInMeters: 950,
        travelTime: 12 * 60
    )
}
