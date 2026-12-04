import Foundation
import Observation

@Observable
final class CinemaDetailViewModel {
    let cinema: Cinema
    let userLocation: UserLocation
    var travelMode = TravelMode.walking
    private(set) var routeState = LoadState.idle
    private(set) var route = noRoute
    private(set) var errorMessage = ""

    private let findRoute: CinemaRouteFinder

    var canFindRoute: Bool {
        userLocation.isKnown
    }

    init(
        cinema: Cinema,
        userLocation: UserLocation,
        findRoute: @escaping CinemaRouteFinder
    ) {
        self.cinema = cinema
        self.userLocation = userLocation
        self.findRoute = findRoute
    }

    func loadRoute() async {
        guard canFindRoute else { return }
        routeState = .loading
        errorMessage = ""
        do {
            route = try await findRoute(userLocation, cinema, travelMode)
            routeState = .loaded
        } catch is CancellationError {
            return
        } catch {
            route = noRoute
            routeState = .failed
            errorMessage = error.localizedDescription
        }
    }
}

func formattedTravelTime(_ travelTime: TimeInterval) -> String {
    "\(Int((travelTime / 60).rounded())) min"
}

func routeSummary(_ route: CinemaRoute) -> String {
    let time = formattedTravelTime(route.travelTime)
    let distance = formattedDistance(route.distanceInMeters)
    if distance.isEmpty {
        return time
    }
    return "\(time)\(textSeparator)\(distance)"
}
