import CoreLocation
import Foundation

// Lab 6: the data types of the Cinemas tab are ready.
// Write the other constants and the functions from task 1 in this file.

/// Distance of a cinema before the app knows where the user is.
nonisolated let unknownDistance: CLLocationDistance = -1

/// A cinema in Wrocław, a plain struct,
/// so the views and tests do not depend on `MKMapItem`.
nonisolated struct Cinema: Identifiable, Hashable {
    let id: String
    let name: String
    let address: String  // empty when unknown
    let phoneNumber: String  // empty when unknown
    let website: String  // empty when unknown
    let latitude: CLLocationDegrees
    let longitude: CLLocationDegrees
    var distanceInMeters = unknownDistance
}

/// Where the user is. `isKnown` is false when the app does not know it.
nonisolated struct UserLocation: Equatable {
    let latitude: CLLocationDegrees
    let longitude: CLLocationDegrees
    let isKnown: Bool
}

let noCinemaSelected = ""
let cinemaNotFound = -1
nonisolated let fallbackCoordinate = CLLocationCoordinate2D(latitude: 51.1100, longitude: 17.0320)
nonisolated let fallbackUserLocation = UserLocation(
    latitude: fallbackCoordinate.latitude,
    longitude: fallbackCoordinate.longitude,
    isKnown: false
)

func cinemaCoordinate(_ cinema: Cinema) -> CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: cinema.latitude, longitude: cinema.longitude)
}

func userCoordinate(_ location: UserLocation) -> CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
}

func distanceInMeters(
    from firstCoordinate: CLLocationCoordinate2D,
    to secondCoordinate: CLLocationCoordinate2D
) -> CLLocationDistance {
    let firstLocation = CLLocation(
        latitude: firstCoordinate.latitude,
        longitude: firstCoordinate.longitude
    )
    let secondLocation = CLLocation(
        latitude: secondCoordinate.latitude,
        longitude: secondCoordinate.longitude
    )
    return firstLocation.distance(from: secondLocation)
}

func cinemasSortedByDistance(_ cinemas: [Cinema], from userLocation: UserLocation) -> [Cinema] {
    let locatedCinemas = cinemas.map { cinema in
        var locatedCinema = cinema
        locatedCinema.distanceInMeters =
            userLocation.isKnown
            ? distanceInMeters(from: userCoordinate(userLocation), to: cinemaCoordinate(cinema))
            : unknownDistance
        return locatedCinema
    }
    return locatedCinemas.sorted(by: isCloser)
}

func isCloser(_ first: Cinema, _ second: Cinema) -> Bool {
    if first.distanceInMeters == unknownDistance {
        if second.distanceInMeters != unknownDistance {
            return false
        }
        return first.name < second.name
    }
    if second.distanceInMeters == unknownDistance {
        return true
    }
    if first.distanceInMeters == second.distanceInMeters {
        return first.name < second.name
    }
    return first.distanceInMeters < second.distanceInMeters
}

func positionOfCinema(_ cinemas: [Cinema], cinemaId: String) -> Int {
    cinemas.firstIndex { $0.id == cinemaId } ?? cinemaNotFound
}

func containsCinema(_ cinemas: [Cinema], cinemaId: String) -> Bool {
    positionOfCinema(cinemas, cinemaId: cinemaId) != cinemaNotFound
}

func formattedDistance(_ distance: CLLocationDistance) -> String {
    guard distance != unknownDistance, distance >= 0 else { return "" }
    let meters = Int(distance.rounded())
    if meters < 1_000 {
        return "\(meters) m"
    }
    let tenthsOfKilometer = Int((distance / 100).rounded())
    return "\(tenthsOfKilometer / 10).\(tenthsOfKilometer % 10) km"
}

func phoneURL(_ cinema: Cinema) -> URL? {
    let phoneNumber = String(
        cinema.phoneNumber.filter { $0.isASCII && ($0.isNumber || $0 == "+") }
    )
    guard phoneNumber.contains(where: \.isNumber) else { return nil }
    return URL(string: "tel:\(phoneNumber)")
}

func hasPhoneNumber(_ cinema: Cinema) -> Bool {
    phoneURL(cinema) != nil
}

func websiteURL(_ cinema: Cinema) -> URL? {
    guard let url = URL(string: cinema.website),
        let scheme = url.scheme?.lowercased(),
        ["http", "https"].contains(scheme),
        url.host != nil
    else {
        return nil
    }
    return url
}

func hasWebsite(_ cinema: Cinema) -> Bool {
    websiteURL(cinema) != nil
}
