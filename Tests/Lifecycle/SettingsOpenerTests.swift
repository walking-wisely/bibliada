import Testing

@MainActor
struct SettingsOpenerTests {
    @Test func aRequestBeforeAttachOpensSettingsWhenAttachComes() {
        let opener = SettingsOpener()
        var opens = 0

        opener.request()
        #expect(opens == 0)
        opener.attach { opens += 1 }

        #expect(opens == 1)
    }

    @Test func manyRequestsBeforeAttachOpenSettingsOnce() {
        let opener = SettingsOpener()
        var opens = 0

        opener.request()
        opener.request()
        opener.attach { opens += 1 }

        #expect(opens == 1)
    }

    @Test func attachWithNoRequestOpensNothing() {
        let opener = SettingsOpener()
        var opens = 0

        opener.attach { opens += 1 }

        #expect(opens == 0)
    }

    @Test func everyRequestAfterAttachOpensSettingsAtOnce() {
        let opener = SettingsOpener()
        var opens = 0
        opener.request()
        opener.attach { opens += 1 }

        opener.request()
        opener.request()

        #expect(opens == 3)
    }
}
