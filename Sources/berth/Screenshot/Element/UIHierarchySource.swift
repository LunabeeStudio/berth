protocol UIHierarchySource: Sendable {
    /// - Returns: the uiautomator dump XML of the screen.
    func xml() async throws -> String
}
