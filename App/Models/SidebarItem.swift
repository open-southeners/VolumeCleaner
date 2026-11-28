/// What the sidebar can select.
enum SidebarItem: Hashable {
    /// A volume or folder to scan, by path.
    case location(String)
    case cleanup
    case tips
}
