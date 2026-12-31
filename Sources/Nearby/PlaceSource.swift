import CoreLocation
import Foundation
import MapKit

/// One place found, with only what the source said about it.
struct PlaceIdea: Identifiable, Hashable {
    let id: String
    let name: String
    /// "Restaurant", or empty when the source didn't say.
    let kind: String
    let address: String
    let latitude: Double
    let longitude: Double
    /// From the middle of town, in meters.
    let distance: Double
    /// Who says so, such as "Apple Maps".
    let source: String
    /// Only for something that happens on a day. Places have none.
    var date: Date?
    var link: URL?
}

/// Somewhere ideas come from. There's one for now, Apple Maps.
@MainActor
protocol PlaceSource {
    var name: String { get }
    /// Gets kinds of places and a town, and nothing anyone wrote.
    func find(_ searches: [String], around town: Town, within reach: Double) async throws -> [PlaceIdea]
}

@MainActor
final class AppleMaps: PlaceSource {
    let name = "Apple Maps"
    /// Behind each idea, to show Apple's own place card.
    private var items: [String: MKMapItem] = [:]

    func item(for idea: PlaceIdea) -> MKMapItem? { items[idea.id] }

    func find(_ searches: [String], around town: Town, within reach: Double) async throws -> [PlaceIdea] {
        let center = CLLocation(latitude: town.latitude, longitude: town.longitude)
        var lists: [[PlaceIdea]] = []
        var failure: Error?
        for search in searches {
            let request = MKLocalSearch.Request(naturalLanguageQuery: search,
                                                region: MKCoordinateRegion(center: center.coordinate, latitudinalMeters: reach * 2, longitudinalMeters: reach * 2))
            request.resultTypes = .pointOfInterest
            request.regionPriority = .required
            request.pointOfInterestFilter = MKPointOfInterestFilter(excluding: Self.neverOutings)
            do {
                let found = try await MKLocalSearch(request: request).start().mapItems
                lists.append(found.compactMap { idea($0, from: center, within: reach) })
            } catch let error as MKError where error.code == .placemarkNotFound {
                lists.append([])
            } catch {
                failure = error
            }
            try Task.checkCancellation()
        }
        if lists.isEmpty, let failure { throw failure }
        return Self.mixed(lists)
    }

    private func idea(_ item: MKMapItem, from center: CLLocation, within reach: Double) -> PlaceIdea? {
        guard let name = item.name, !name.isEmpty else { return nil }
        let distance = item.location.distance(from: center)
        guard distance <= reach else { return nil }
        let point = item.location.coordinate
        let id = item.identifier?.rawValue ?? "\(name) \(point.latitude) \(point.longitude)"
        items[id] = item
        let address = item.addressRepresentations?.fullAddress(includingRegion: false, singleLine: true) ?? item.address?.shortAddress ?? ""
        return PlaceIdea(id: id, name: name, kind: Self.kind(item.pointOfInterestCategory), address: address,
                         latitude: point.latitude, longitude: point.longitude, distance: distance, source: self.name)
    }

    /// The first from each search, then the second, so one kind doesn't fill
    /// the list. A name comes once.
    static func mixed(_ lists: [[PlaceIdea]], limit: Int = 12) -> [PlaceIdea] {
        var names: Set<String> = []
        var all: [PlaceIdea] = []
        for place in 0..<(lists.map(\.count).max() ?? 0) {
            for list in lists where place < list.count && names.insert(list[place].name.lowercased()).inserted { all.append(list[place]) }
        }
        return Array(all.prefix(limit))
    }

    private static let neverOutings: [MKPointOfInterestCategory] = [
        .airport, .airportTerminal, .animalService, .atm, .automotiveDealership, .automotiveRepair, .bank, .carRental, .evCharger, .fireStation,
        .gasStation, .hospital, .hotel, .laundry, .mailbox, .parking, .pharmacy, .police, .postOffice, .publicTransport, .restArea, .restroom, .school,
    ]

    private static func kind(_ category: MKPointOfInterestCategory?) -> String {
        switch category {
        case .restaurant: "Restaurant"
        case .cafe: "Café"
        case .bakery: "Bakery"
        case .brewery: "Brewery"
        case .winery: "Winery"
        case .nightlife: "Bar"
        case .foodMarket: "Food market"
        case .museum: "Museum"
        case .theater: "Theater"
        case .movieTheater: "Movie theater"
        case .library: "Library"
        case .planetarium: "Planetarium"
        case .aquarium: "Aquarium"
        case .zoo: "Zoo"
        case .park: "Park"
        case .nationalPark: "National park"
        case .beach: "Beach"
        case .marina: "Marina"
        case .hiking: "Hiking"
        case .scenicView: "Scenic view"
        case .picnicArea: "Picnic area"
        case .swimming: "Swimming"
        case .castle: "Castle"
        case .landmark: "Landmark"
        case .store: "Store"
        case .bowling: "Bowling"
        case .miniGolf: "Mini golf"
        case .skating: "Skating"
        case .rockClimbing: "Climbing"
        default: ""
        }
    }
}
