import CoreLocation

func findUserLocation() async -> UserLocation {
    await withTaskGroup(of: UserLocation.self) { group in
        group.addTask {
            await findFreshUserLocation()
        }
        group.addTask {
            do {
                try await Task.sleep(for: .seconds(10))
            } catch {
                return fallbackUserLocation
            }
            return fallbackUserLocation
        }
        let result = await group.next() ?? fallbackUserLocation
        group.cancelAll()
        return result
    }
}

func lastKnownUserLocation() -> UserLocation {
    guard let location = CLLocationManager().location else {
        return fallbackUserLocation
    }
    return UserLocation(
        latitude: location.coordinate.latitude,
        longitude: location.coordinate.longitude,
        isKnown: true
    )
}

private func findFreshUserLocation() async -> UserLocation {
    let session = CLServiceSession(authorization: .whenInUse)
    defer { session.invalidate() }
    do {
        for try await update in CLLocationUpdate.liveUpdates() {
            if update.authorizationDenied {
                return fallbackUserLocation
            }
            guard let location = update.location else { continue }
            return UserLocation(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                isKnown: true
            )
        }
    } catch {
        return fallbackUserLocation
    }
    return fallbackUserLocation
}
