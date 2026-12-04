import MapKit
import Observation

@Observable
final class CinemaMapViewModel {
    private(set) var cinemas: [Cinema]
    private(set) var userLocation = fallbackUserLocation
    private(set) var selectedCinemaId = noCinemaSelected
    private(set) var isLocating = false
    var visibleRegion = wroclawMapRegion

    private let findUserLocation: UserLocationFinder
    private let lastKnownLocation: LastKnownLocationReader
    private var hasRequestedLocation = false

    var isLocationUnavailable: Bool {
        hasRequestedLocation && !isLocating && !userLocation.isKnown
    }

    init(
        cinemas: [Cinema],
        findUserLocation: @escaping UserLocationFinder,
        lastKnownLocation: @escaping LastKnownLocationReader = { fallbackUserLocation }
    ) {
        self.cinemas = cinemasSortedByDistance(cinemas, from: fallbackUserLocation)
        self.findUserLocation = findUserLocation
        self.lastKnownLocation = lastKnownLocation
    }

    func locateUser() async {
        guard !isLocating else { return }
        isLocating = true
        hasRequestedLocation = true

        let lastKnown = lastKnownLocation()
        if lastKnown.isKnown {
            updateLocation(lastKnown)
        }

        let freshLocation = await findUserLocation()
        if freshLocation.isKnown || !userLocation.isKnown {
            updateLocation(freshLocation)
        }
        isLocating = false
    }

    func locateUserIfNeeded() async {
        guard !hasRequestedLocation else { return }
        await locateUser()
    }

    func toggleCinema(_ cinemaId: String) {
        guard containsCinema(cinemas, cinemaId: cinemaId) else { return }
        if selectedCinemaId == cinemaId {
            selectedCinemaId = noCinemaSelected
        } else {
            selectedCinemaId = cinemaId
        }
    }

    private func updateLocation(_ location: UserLocation) {
        userLocation = location
        cinemas = cinemasSortedByDistance(cinemas, from: location)
    }
}
