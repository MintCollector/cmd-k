import Testing
@testable import CmdKCore

private let sample = tree(["Edit", "Undo"], ["Edit", "Writing Tools", "Show Writing Tools"], ["Edit", "Writing Tools", "Proofread"],
                          ["View", "Command Palette"])

@Test func groupsAreTopLevelMenusWithEveryRunnableItem() {
    let groups = MenuOutline.groups(sample, query: "")
    #expect(groups.map(\.title) == ["Edit", "View"])
    #expect(groups[0].items.map(\.path) == [["Edit", "Undo"], ["Edit", "Writing Tools", "Show Writing Tools"],
                                            ["Edit", "Writing Tools", "Proofread"]])
}

@Test func searchKeepsOnlyGroupsWithMatches() {
    let groups = MenuOutline.groups(sample, query: "proof")
    #expect(groups.map(\.title) == ["Edit"])
    #expect(groups[0].items.map(\.path) == [["Edit", "Writing Tools", "Proofread"]])
}

@Test func searchingASubmenuNameListsItsItems() {
    #expect(MenuOutline.groups(sample, query: "writing").flatMap(\.items).map(\.path)
            == [["Edit", "Writing Tools", "Show Writing Tools"], ["Edit", "Writing Tools", "Proofread"]])
    #expect(MenuOutline.groups(sample, query: "  ").map(\.title) == ["Edit", "View"])
}
