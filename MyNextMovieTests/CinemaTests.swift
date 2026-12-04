import CoreLocation
import MapKit
import Testing

@testable import MyNextMovie

@MainActor
struct CinemaTests {
    @Test func sortsCinemasClosestFirst() {
        let cinemas = cinemasSortedByDistance(testCinemas, from: testUserLocation)
        #expect(
            namesOf(cinemas) == [
                "DCF",
                "Kino Nowe Horyzonty",
                "Multikino Pasaż Grunwaldzki",
                "Helios Magnolia",
            ])
    }

    @Test func measuresDistanceOfEveryCinema() {
        let cinemas = cinemasSortedByDistance(testCinemas, from: testUserLocation)
        #expect(cinemas.allSatisfy { $0.distanceInMeters > 0 })
        #expect(cinemas.allSatisfy { $0.distanceInMeters != unknownDistance })
    }

    @Test func sortsCinemasAtTheSameDistanceByName() {
        var first = testCinemaDCF
        first.distanceInMeters = 500
        var second = testCinemaHelios
        second.distanceInMeters = 500
        #expect(isCloser(first, second))
        #expect(!isCloser(second, first))
    }

    @Test func findsPositionOfCinema() {
        #expect(positionOfCinema(testCinemas, cinemaId: testCinemaDCF.id) == 2)
        #expect(positionOfCinema(testCinemas, cinemaId: "missing") == cinemaNotFound)
        #expect(containsCinema(testCinemas, cinemaId: testCinemaDCF.id))
        #expect(!containsCinema(testCinemas, cinemaId: "missing"))
    }

    @Test func unknownDistanceIsEmptyText() {
        #expect(formattedDistance(unknownDistance).isEmpty)
        #expect(formattedDistance(850) == "850 m")
        #expect(formattedDistance(2_400) == "2.4 km")
    }

    @Test func phoneLinkHasOnlyDigits() throws {
        let url = try #require(phoneURL(testCinemaNoweHoryzonty))
        #expect(url.absoluteString == "tel:+48717864566")
        #expect(hasPhoneNumber(testCinemaNoweHoryzonty))
    }

    @Test func noPhoneOrWebsiteMeansNoLink() {
        #expect(phoneURL(testCinemaHelios) == nil)
        #expect(websiteURL(testCinemaHelios) == nil)
        #expect(!hasPhoneNumber(testCinemaHelios))
        #expect(!hasWebsite(testCinemaHelios))
    }
}

@MainActor
struct WroclawCinemasTests {
    @Test func everyCinemaIsOnTheStartMap() {
        #expect(
            wroclawCinemas.allSatisfy {
                isInRegion(cinemaCoordinate($0), wroclawMapRegion)
            }
        )
    }

    @Test func idsAreUnique() {
        #expect(Set(wroclawCinemas.map(\.id)).count == wroclawCinemas.count)
    }

    @Test func everyCinemaHasAddressAndWebsite() {
        #expect(wroclawCinemas.allSatisfy { !$0.address.isEmpty })
        #expect(wroclawCinemas.allSatisfy(hasWebsite))
    }

    @Test func pointOutsideRegionIsNotOnTheMap() {
        let coordinate = CLLocationCoordinate2D(latitude: 40, longitude: -74)
        #expect(!isInRegion(coordinate, wroclawMapRegion))
    }
}

@MainActor
struct MapKitConversionTests {
    @Test func mapItemForCinemaKeepsNameAndPosition() {
        let mapItem = mapItemForCinema(testCinemaDCF)
        #expect(mapItem.name == testCinemaDCF.name)
        #expect(mapItem.location.coordinate.latitude == testCinemaDCF.latitude)
        #expect(mapItem.location.coordinate.longitude == testCinemaDCF.longitude)
    }

    @Test func travelModeBecomesMapKitTransportType() {
        #expect(transportTypeForMapKit(.walking) == .walking)
        #expect(transportTypeForMapKit(.driving) == .automobile)
    }
}
