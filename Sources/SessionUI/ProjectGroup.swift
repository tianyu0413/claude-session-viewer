import SessionCore
import Foundation

package struct ProjectGroup: Identifiable {
    package let id: String
    package let title: String
    let path: String
    let sessions: [Session]

    // Keep the first appearance of each project in the activity-sorted session list.
    package static func group(_ items: [Session]) -> [ProjectGroup] {
        let groups = Dictionary(grouping:items, by:\.projectID)
        var seen = Set<String>()
        let projects = items.filter { seen.insert($0.projectID).inserted }
        let names = Dictionary(grouping:projects, by:\.folder)
        return projects.map { project in
            let path = project.cwd.isEmpty ? project.id.deletingLastPathComponent().path : project.cwd
            var title = project.folder
            if let peers = names[title], peers.count > 1 {
                let parts = (path as NSString).pathComponents
                let others = peers.filter { $0.projectID != project.projectID }.map {
                    (($0.cwd.isEmpty ? $0.id.deletingLastPathComponent().path : $0.cwd) as NSString).pathComponents
                }
                var depth = 1
                while depth < parts.count && others.contains(where: { $0.suffix(depth) == parts.suffix(depth) }) {
                    depth += 1
                }
                title = NSString.path(withComponents:Array(parts.suffix(depth)))
            }
            return ProjectGroup(id:project.projectID, title:title, path:path, sessions:groups[project.projectID] ?? [])
        }
    }
}
