import CoreLocation
import Foundation
import MapKit

/// Turns what someone types, or roughly where they are, into a town. Only the
/// name and the middle of town are kept.
@MainActor
enum TownFinder {
    enum Trouble: Error {
        case nothing, offline, notAllowed

        var words: String {
            switch self {
            case .nothing: "Apple Maps didn't find that town. Adding the state or country can help."
            case .offline: "Apple Maps can't be reached right now. You can choose a town once you're back online."
            case .notAllowed: "Lifeform isn't allowed to see your location. You can type a town instead."
            }
        }
    }

    /// The towns with that name, up to five.
    static func towns(named words: String) async throws -> [Town] {
        let request = MKLocalSearch.Request(naturalLanguageQuery: words)
        request.resultTypes = .address
        request.addressFilter = MKAddressFilter(including: .locality)
        var towns: [Town] = []
        do {
            towns = try await MKLocalSearch(request: request).start().mapItems.compactMap { town($0) }
        } catch let error as MKError where error.code == .placemarkNotFound {
            // An address lookup may still know it.
        } catch {
            throw Trouble.offline
        }
        if towns.isEmpty { towns = ((try? await MKGeocodingRequest(addressString: words)?.mapItems) ?? []).compactMap { town($0) } }
        var seen: Set<String> = []
        towns = towns.filter { seen.insert($0.name).inserted }
        guard !towns.isEmpty else { throw Trouble.nothing }
        return Array(towns.prefix(5))
    }

    /// Asks once for an approximate location and keeps only the town.
    static func townNearHere() async throws -> Town {
        let here: CLLocation
        do {
            here = try await finder.find()
        } catch let trouble as Trouble {
            throw trouble
        } catch {
            throw Trouble.offline
        }
        guard let items = try? await MKReverseGeocodingRequest(location: here)?.mapItems else { throw Trouble.offline }
        guard let found = items.lazy.compactMap({ town($0) }).first else { throw Trouble.nothing }
        // The middle of town, so where they were isn't kept.
        if let middle = try? await towns(named: found.name).first(where: { $0.name == found.name }) { return middle }
        return Town(name: found.name, latitude: (here.coordinate.latitude * 20).rounded() / 20, longitude: (here.coordinate.longitude * 20).rounded() / 20)
    }

    /// False until the app's Info has the sentence Apple shows when it asks.
    static var canUseLocation: Bool { Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") != nil }

    private static let finder = LocationOnce()

    private static func town(_ item: MKMapItem) -> Town? {
        let address = item.addressRepresentations
        guard let name = address?.cityWithContext ?? address?.cityName, !name.isEmpty else { return nil }
        let point = item.location.coordinate
        return Town(name: name, latitude: point.latitude, longitude: point.longitude)
    }
}

/// One approximate location, and then it stops.
private final class LocationOnce: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation, Error>?
    private var isLocating = false

    @MainActor
    func find() async throws -> CLLocation {
        finish(.failure(CancellationError()))
        return try await withCheckedThrowingContinuation { continuation in
            waiting = continuation
            isLocating = false
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyReduced
            proceed()
        }
    }

    private func proceed() {
        guard waiting != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(.failure(TownFinder.Trouble.notAllowed))
        default:
            guard !isLocating else { return }
            isLocating = true
            manager.requestLocation()
        }
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        let continuation = waiting
        waiting = nil
        continuation?.resume(with: result)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { proceed() }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let here = locations.last { finish(.success(here)) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let isDenied = (error as? CLError)?.code == .denied
        finish(.failure(isDenied ? TownFinder.Trouble.notAllowed : error))
    }
}
