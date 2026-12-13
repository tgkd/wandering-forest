import XCTest

final class AppPolicyTests: XCTestCase {
    func testAppRuleIncludesNestedHelpersButNotOtherInstallations() {
        let rules = ["/Applications/Example.app"]
        XCTAssertTrue(AppPolicy.blocks(rules, executable: "/Applications/Example.app/Contents/MacOS/Example"))
        XCTAssertTrue(AppPolicy.blocks(rules, executable: "/Applications/Example.app/Contents/Helpers/Child.app/Contents/MacOS/Child"))
        XCTAssertFalse(AppPolicy.blocks(rules, executable: "/Applications/Example.app.backup/Contents/MacOS/Example"))
        XCTAssertFalse(AppPolicy.blocks(rules, executable: "/tmp/Example.app/Contents/MacOS/Example"))
        XCTAssertFalse(AppPolicy.blocks([], executable: "/Applications/Example.app/Contents/MacOS/Example"))
    }

    func testCommandRuleRequiresExactExecutable() {
        let rules = ["/usr/bin/tool"]
        XCTAssertTrue(AppPolicy.blocks(rules, executable: "/usr/bin/tool"))
        XCTAssertFalse(AppPolicy.blocks(rules, executable: "/usr/bin/tool2"))
        XCTAssertFalse(AppPolicy.blocks(rules, executable: nil))
    }
}
