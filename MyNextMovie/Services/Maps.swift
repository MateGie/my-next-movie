import CoreLocation
import MapKit

typealias UserLocationFinder = () async -> UserLocation
typealias LastKnownLocationReader = () -> UserLocation
typealias CinemaRouteFinder =
    (_ userLocation: UserLocation, _ cinema: Cinema, _ travelMode: TravelMode) async throws
    -> CinemaRoute

enum TravelMode: Equatable {
    case walking
    case driving
}

struct CinemaRoute {
    let line: MKPolyline
    let distanceInMeters: CLLocationDistance
    let travelTime: TimeInterval
}

struct NoRouteFound: LocalizedError {
    var errorDescription: String? { "Maps found no way to this cinema." }
}

let noRoute = CinemaRoute(
    line: MKPolyline(coordinates: [], count: 0),
    distanceInMeters: unknownDistance,
    travelTime: 0
)

func findMapKitRoute(
    userLocation: UserLocation,
    cinema: Cinema,
    travelMode: TravelMode
) async throws -> CinemaRoute {
    let request = MKDirections.Request()
    let coordinate = userCoordinate(userLocation)
    request.source = MKMapItem(
        location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude),
        address: nil
    )
    request.destination = mapItemForCinema(cinema)
    request.transportType = transportTypeForMapKit(travelMode)
    let response = try await MKDirections(request: request).calculate()
    guard let route = response.routes.first else { throw NoRouteFound() }
    return CinemaRoute(
        line: route.polyline,
        distanceInMeters: route.distance,
        travelTime: route.expectedTravelTime
    )
}

func mapItemForCinema(_ cinema: Cinema) -> MKMapItem {
    let coordinate = cinemaCoordinate(cinema)
    let address =
        cinema.address.isEmpty
        ? nil
        : MKAddress(fullAddress: cinema.address, shortAddress: nil)
    let mapItem = MKMapItem(
        location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude),
        address: address
    )
    mapItem.name = cinema.name
    return mapItem
}

func transportTypeForMapKit(_ travelMode: TravelMode) -> MKDirectionsTransportType {
    travelMode == .walking ? .walking : .automobile
}

func openCinemaInMaps(_ cinema: Cinema, travelMode: TravelMode) {
    let directionsMode =
        travelMode == .walking
        ? MKLaunchOptionsDirectionsModeWalking
        : MKLaunchOptionsDirectionsModeDriving
    mapItemForCinema(cinema).openInMaps(
        launchOptions: [MKLaunchOptionsDirectionsModeKey: directionsMode]
    )
}

func findLookAroundScene(_ cinema: Cinema) async -> MKLookAroundScene? {
    let request = MKLookAroundSceneRequest(coordinate: cinemaCoordinate(cinema))
    return try? await request.scene
}
