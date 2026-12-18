import Testing
@testable import VolumeCleanerCore

@Suite(.englishText) struct TOMLSettingsTests {
    @Test func readsTablesKeysAndValues() {
        let settings = TOMLSettings("""
        # global settings
        top = "value"

        [install]
          linker = "isolated"   # with a comment
        globalStore=true
        cache = 'single # not a comment'

        [ "build" ]
        target-dir = "/tmp/target"
        """)
        #expect(settings.value("top") == "value")
        #expect(settings.value("linker", in: "install") == "isolated")
        #expect(settings.bool("globalStore", in: "install") == true)
        #expect(settings.value("cache", in: "install") == "single # not a comment")
        #expect(settings.value("target-dir", in: "build") == "/tmp/target")
        #expect(settings.hasTable("install"))
        #expect(!settings.hasTable("run"))
    }

    @Test func booleansQuotedOrNot() {
        let settings = TOMLSettings("[a]\nx = \"true\"\ny = FALSE\nz = 1\n")
        #expect(settings.bool("x", in: "a") == true)
        #expect(settings.bool("y", in: "a") == false)
        #expect(settings.bool("z", in: "a") == nil)
        #expect(settings.bool("missing", in: "a") == nil)
    }

    @Test func dottedKeysBelongToTheirTable() {
        let settings = TOMLSettings("install.globalStore = true\n[build]\nrustc.wrapper = \"sccache\"\n")
        #expect(settings.bool("globalStore", in: "install") == true)
        #expect(settings.value("wrapper", in: "build.rustc") == "sccache")
        #expect(settings.value("install.globalStore") == nil)
    }

    @Test func commentedOutAndOtherTablesDoNotCount() {
        let settings = TOMLSettings("""
        [install]
        # globalStore = true
        [install.scopes]
        globalStore = true
        [[registry]]
        globalStore = true
        """)
        #expect(settings.bool("globalStore", in: "install") == nil)
        #expect(settings.bool("globalStore", in: "install.scopes") == true)
        #expect(settings.bool("globalStore", in: "registry") == nil)
    }

    @Test func windowsLineEndingsAndEmptyText() {
        #expect(TOMLSettings("[install]\r\nglobalStore = true\r\n").bool("globalStore", in: "install") == true)
        #expect(TOMLSettings("").tables.isEmpty)
    }
}
