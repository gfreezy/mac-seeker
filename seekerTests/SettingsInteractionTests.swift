import AppKit
import XCTest
@testable import seeker

@MainActor
final class SettingsInteractionTests: XCTestCase {
    func testEditingShortcutsReachTheActiveTextField() async throws {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        let previousWindowMenu = application.windowsMenu
        ApplicationMenu.install()
        defer {
            application.mainMenu = previousMenu
            application.windowsMenu = previousWindowMenu
        }

        let pasteboard = NSPasteboard.general
        let previousItems = (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
        defer {
            pasteboard.clearContents()
            if !previousItems.isEmpty { pasteboard.writeObjects(previousItems) }
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 100),
            styleMask: [.titled, .closable], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let field = NSTextField(string: "example.com")
        field.frame = NSRect(x: 20, y: 30, width: 350, height: 24)
        window.contentView?.addSubview(field)
        application.activate(ignoringOtherApps: true)
        try await Task.sleep(for: .milliseconds(100))
        window.makeKeyAndOrderFront(nil)
        window.makeKey()
        window.makeFirstResponder(field)
        try await Task.sleep(for: .milliseconds(100))
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        editor.smartInsertDeleteEnabled = false
        let menu = try XCTUnwrap(application.mainMenu)
        XCTAssertTrue(application.keyWindow === window, "Test window must be key (isKey: \(window.isKeyWindow), active: \(application.isActive))")
        XCTAssertTrue(application.target(forAction: #selector(NSText.copy(_:))) as? NSTextView === editor, "Copy must target the field editor")

        func press(_ key: String, code: UInt16) async throws {
            let event = try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: key, charactersIgnoringModifiers: key,
                isARepeat: false, keyCode: code
            ))
            menu.update()
            XCTAssertTrue(menu.performKeyEquivalent(with: event), "Command-\(key) was not handled")
            try await Task.sleep(for: .milliseconds(50))
        }

        try await press("a", code: 0)
        XCTAssertEqual(editor.selectedRange(), NSRange(location: 0, length: 11))
        try await press("c", code: 8)
        XCTAssertTrue(pasteboard.string(forType: .string) == "example.com", "Copy did not update the pasteboard")
        try await press("x", code: 7)
        XCTAssertEqual(editor.string, "")
        try await press("v", code: 9)
        XCTAssertEqual(editor.string, "example.com")
    }

    func testRuleSearchMatchesValuesTypesActionsAndGroupsWithoutChangingConfiguration() throws {
        let (service, controller, search, table) = try makeRulesController()
        let original = service.configuration.rules
        let cases: [(String, Int)] = [
            ("SECOND.EXAMPLE", 1), ("Domain Suffix", 2), ("DOMAIN-SUFFIX", 2),
            ("proxy", 2), ("WORK", 2), ("reject", 1), ("  first.example  ", 1),
            ("no-such-rule", 0), ("", 5),
        ]
        for (query, expectedCount) in cases {
            searchRules(query, controller: controller, search: search)
            XCTAssertEqual(table.numberOfRows, expectedCount, query)
        }
        XCTAssertEqual(service.configuration.rules, original)
        XCTAssertFalse(service.isDirty)
    }

    func testSearchCancelButtonRestoresAllRules() throws {
        let (_, controller, search, table) = try makeRulesController()
        searchRules("work", controller: controller, search: search)
        let cell = try XCTUnwrap(search.cell as? NSSearchFieldCell)
        let cancel = try XCTUnwrap(cell.cancelButtonCell)
        cancel.performClick(search)
        XCTAssertEqual(search.stringValue, "")
        XCTAssertEqual(table.numberOfRows, 5)
    }

    func testEditingAndDeletingFilteredRulesUseTheirOriginalIndices() throws {
        let (service, controller, search, table) = try makeRulesController()
        searchRules("work", controller: controller, search: search)
        table.selectRowIndexes(IndexSet(integer: 1), byExtendingSelection: false)
        let value = try XCTUnwrap(descendants(of: controller.view, as: CallbackTextField.self).first)
        XCTAssertEqual(value.stringValue, "second.example")

        value.stringValue = "renamed.example"
        value.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: value))
        XCTAssertEqual(service.configuration.rules[3], "DOMAIN-SUFFIX,renamed.example,PROXY(work)")
        XCTAssertEqual(service.configuration.rules[1], "DOMAIN-SUFFIX,first.example,PROXY(work)")
        XCTAssertEqual(table.selectedRow, 1)

        try button(in: controller, title: "Delete").performClick(nil)
        XCTAssertEqual(service.configuration.rules, [
            "DOMAIN,hidden.example,DIRECT", "DOMAIN-SUFFIX,first.example,PROXY(work)",
            "IP-CIDR,10.0.0.0/8,DIRECT", "MATCH,REJECT",
        ])
        XCTAssertEqual(table.numberOfRows, 1)
        XCTAssertEqual(table.selectedRow, -1)
    }

    func testFilteredMoveAndAddKeepTheIntendedSelection() throws {
        let (service, controller, search, table) = try makeRulesController()
        searchRules("work", controller: controller, search: search)
        table.selectRowIndexes(IndexSet(integer: 1), byExtendingSelection: false)
        let up = try XCTUnwrap(descendants(of: controller.view, as: NSButton.self).first { $0.toolTip == "Move Up" })
        up.performClick(nil)
        XCTAssertEqual(service.configuration.rules[1], "DOMAIN-SUFFIX,second.example,PROXY(work)")
        XCTAssertEqual(service.configuration.rules[2], "IP-CIDR,10.0.0.0/8,DIRECT")
        XCTAssertEqual(service.configuration.rules[3], "DOMAIN-SUFFIX,first.example,PROXY(work)")
        XCTAssertEqual(table.selectedRow, 0)

        try button(in: controller, title: "Add").performClick(nil)
        XCTAssertEqual(search.stringValue, "")
        XCTAssertEqual(service.configuration.rules[2], "MATCH,DIRECT")
        XCTAssertEqual(table.selectedRow, 2)
        XCTAssertEqual(table.numberOfRows, 6)
    }

    func testEditingARuleThatStopsMatchingKeepsItsEditorAlive() throws {
        let (service, controller, search, table) = try makeRulesController()
        searchRules("second.example", controller: controller, search: search)
        table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        let value = try XCTUnwrap(descendants(of: controller.view, as: CallbackTextField.self).first)
        value.stringValue = "renamed.example"
        value.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: value))
        XCTAssertEqual(table.numberOfRows, 0)
        XCTAssertTrue(descendants(of: controller.view, as: CallbackTextField.self).first === value)

        value.stringValue = "renamed-again.example"
        value.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: value))
        XCTAssertEqual(service.parsedRules[3].value, "renamed-again.example")
        searchRules("", controller: controller, search: search)
        XCTAssertEqual(table.selectedRow, 3)
    }

    func testServerSearchMatchesNamesAddressesProtocolsAndSourcesWithoutChangingConfiguration() throws {
        let (service, controller, search, table) = try makeServersController()
        defer { withExtendedLifetime(controller) {} }
        let originalLocal = service.configuration.servers
        let originalRemote = service.remoteServers
        let cases: [(String, Int)] = [
            ("TOKYO", 2), ("remote-tokyo.example", 1), ("HYSTERIA2", 1),
            ("VLESS", 1), ("local", 2), ("remote", 2), ("primary", 1),
            ("  SOCKS5  ", 1), ("no-such-server", 0), ("", 4),
        ]
        for (query, expectedCount) in cases {
            searchServers(query, search: search)
            XCTAssertEqual(table.numberOfRows, expectedCount, query)
        }
        XCTAssertEqual(service.configuration.servers, originalLocal)
        XCTAssertEqual(service.remoteServers, originalRemote)
        XCTAssertFalse(service.isDirty)
    }

    func testEditingAndDeletingFilteredServersUseTheirIDs() throws {
        let (service, controller, search, table) = try makeServersController()
        let remote = service.remoteServers
        searchServers("Tokyo", search: search)
        table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        let name = try XCTUnwrap(descendants(of: controller.view, as: CallbackTextField.self).first)
        XCTAssertEqual(name.stringValue, "Tokyo")
        name.stringValue = "Tokyo Renamed"
        name.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: name))
        XCTAssertEqual(service.localServers[0].name, "Hidden Local")
        XCTAssertEqual(service.localServers[1].name, "Tokyo Renamed")
        XCTAssertEqual(table.selectedRow, 0)

        try button(in: controller, identifier: "servers.delete").performClick(nil)
        XCTAssertEqual(service.localServers.map(\.name), ["Hidden Local"])
        XCTAssertEqual(service.remoteServers, remote)
        XCTAssertEqual(table.numberOfRows, 1)
        XCTAssertEqual(table.selectedRow, -1)
    }

    func testFilteredRemoteServersRemainReadOnly() throws {
        let (service, controller, search, table) = try makeServersController()
        let originalLocal = service.localServers
        let originalRemote = service.remoteServers
        searchServers("Tokyo", search: search)
        table.selectRowIndexes(IndexSet(integer: 1), byExtendingSelection: false)
        XCTAssertTrue(descendants(of: controller.view, as: CallbackTextField.self).isEmpty)
        XCTAssertTrue(descendants(of: controller.view, as: NSTextField.self).contains { $0.stringValue == "remote-tokyo.example:443" })
        try button(in: controller, identifier: "servers.delete").performClick(nil)
        XCTAssertEqual(service.localServers, originalLocal)
        XCTAssertEqual(service.remoteServers, originalRemote)
        XCTAssertFalse(service.isDirty)
    }

    func testEditingAServerThatStopsMatchingKeepsItsEditorAlive() throws {
        let (service, controller, search, table) = try makeServersController()
        searchServers("Tokyo", search: search)
        table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        let fields = descendants(of: controller.view, as: CallbackTextField.self)
        let name = try XCTUnwrap(fields.first)
        let address = try XCTUnwrap(fields.first { $0.placeholderString == "host:port" })
        name.stringValue = "Renamed"
        name.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: name))
        address.stringValue = "renamed.example:8443"
        address.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: address))
        XCTAssertEqual(table.numberOfRows, 1)
        XCTAssertEqual(table.selectedRow, -1)
        XCTAssertTrue(descendants(of: controller.view, as: CallbackTextField.self).first === name)
        XCTAssertEqual(service.localServers[1].addr, "renamed.example:8443")
        XCTAssertEqual(service.remoteServers[0].name, "Tokyo")
        searchServers("", search: search)
        XCTAssertEqual(table.selectedRow, 1)
    }

    func testServerSearchCancelButtonRestoresAllServers() throws {
        let (_, controller, search, table) = try makeServersController()
        defer { withExtendedLifetime(controller) {} }
        searchServers("remote", search: search)
        let cell = try XCTUnwrap(search.cell as? NSSearchFieldCell)
        let cancel = try XCTUnwrap(cell.cancelButtonCell)
        cancel.performClick(search)
        XCTAssertEqual(search.stringValue, "")
        XCTAssertEqual(table.numberOfRows, 4)
    }

    private func makeServersController() throws -> (ConfigurationService, ServersViewController, NSSearchField, NSTableView) {
        let service = ConfigurationService(configPath: "/tmp/unused-seeker-settings-test.yml")
        service.configuration.servers = [
            ProxyServer(name: "Hidden Local", addr: "local.example:8080", protocol: .http),
            ProxyServer(name: "Tokyo", addr: "tokyo.example:443", protocol: .hysteria2),
        ]
        service.remoteConfigService.remoteServers = [
            ProxyServer(name: "Tokyo", addr: "remote-tokyo.example:443", protocol: .vless,
                        source: .remote(url: "https://subscriptions.example/primary")),
            ProxyServer(name: "Singapore", addr: "sg.example:1080", protocol: .socks5,
                        source: .remote(url: "https://subscriptions.example/secondary")),
        ]
        let controller = ServersViewController(service: service, onChange: {})
        let search = try XCTUnwrap(descendants(of: controller.view, as: NSSearchField.self).first)
        let table = try XCTUnwrap(descendants(of: controller.view, as: NSTableView.self).first)
        return (service, controller, search, table)
    }

    private func searchServers(_ query: String, search: NSSearchField) {
        search.stringValue = query
        XCTAssertTrue(search.sendAction(search.action, to: search.target))
    }

    private func makeRulesController() throws -> (ConfigurationService, RulesViewController, NSSearchField, NSTableView) {
        let service = ConfigurationService(configPath: "/tmp/unused-seeker-settings-test.yml")
        service.configuration.rules = [
            "DOMAIN,hidden.example,DIRECT", "DOMAIN-SUFFIX,first.example,PROXY(work)",
            "IP-CIDR,10.0.0.0/8,DIRECT", "DOMAIN-SUFFIX,second.example,PROXY(work)",
            "MATCH,REJECT",
        ]
        let controller = RulesViewController(service: service, onChange: {})
        let search = try XCTUnwrap(descendants(of: controller.view, as: NSSearchField.self).first)
        let table = try XCTUnwrap(descendants(of: controller.view, as: NSTableView.self).first)
        return (service, controller, search, table)
    }

    private func searchRules(_ query: String, controller: RulesViewController, search: NSSearchField) {
        search.stringValue = query
        XCTAssertTrue(search.sendAction(search.action, to: search.target))
    }

    private func button(in controller: NSViewController, title: String) throws -> NSButton {
        try XCTUnwrap(descendants(of: controller.view, as: NSButton.self).first { $0.title == title })
    }

    private func button(in controller: NSViewController, identifier: String) throws -> NSButton {
        try XCTUnwrap(descendants(of: controller.view, as: NSButton.self).first { $0.accessibilityIdentifier() == identifier })
    }

    private func descendants<T: NSView>(of view: NSView, as type: T.Type) -> [T] {
        ((view as? T).map { [$0] } ?? [])
            + view.subviews.flatMap { descendants(of: $0, as: type) }
    }
}
