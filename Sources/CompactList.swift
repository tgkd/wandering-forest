import SwiftUI

@MainActor
@Observable
final class CompactList {
    var search = ""
    private(set) var groups = [Row]()

    func update(_ connections: [Connection]) {
        let rows = search.isEmpty ? connections : connections.filter { $0.matches(search) }
        let existing = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
        let updated = AppGroup.group(rows).map { group in
            guard let row = existing[group.id] else { return Row(group) }
            if row.rate != group.rate { row.rate = group.rate }
            if row.count != group.items.count { row.count = group.items.count }
            if row.items != group.items { row.items = group.items }
            return row
        }
        if !groups.elementsEqual(updated, by: { $0 === $1 }) { groups = updated }
    }

    @MainActor
    @Observable
    final class Row: Identifiable {
        let id: String
        let name: String
        let icon: NSImage?
        var items: [Connection]
        var count: Int
        var rate: Traffic

        init(_ group: AppGroup) {
            id = group.id
            name = group.name
            items = group.items
            count = group.items.count
            rate = group.rate
            icon = group.items.first?.applicationPath.map { NSWorkspace.shared.icon(forFile: $0) }
        }
    }
}
