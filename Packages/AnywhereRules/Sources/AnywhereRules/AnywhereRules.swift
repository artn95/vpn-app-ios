import Foundation

public enum AnywhereRules {
    /// Location of the bundled routing rules database.
    public static var databaseURL: URL? {
        Bundle.module.url(forResource: "Rules", withExtension: "db")
    }
}
