import Foundation
import Testing

/// Pins what the settings rows' number fields accept: finite numbers only, and whole numbers that fit an `Int`.
struct NumericInputTests {
    @Test(arguments: ["nan", "NaN", "inf", "-inf", "infinity", "", "abc"])
    func textThatIsNotAFiniteNumberIsRejected(_ text: String) {
        #expect(NumericInput.parse(text) == nil)
        #expect(NumericInput.parseInt(text) == nil)
    }

    @Test(arguments: ["1e19", "99999999999999999999", "-1e19", "9223372036854775808"])
    func aWholeNumberBeyondIntIsRejected(_ text: String) {
        #expect(NumericInput.parseInt(text) == nil)
    }

    @Test
    func ordinaryEntriesParseAndRound() {
        #expect(NumericInput.parse(" 0.5 ") == 0.5)
        #expect(NumericInput.parseInt(" 2.6 ") == 3)
        #expect(NumericInput.parseInt("-4") == -4)
    }
}
