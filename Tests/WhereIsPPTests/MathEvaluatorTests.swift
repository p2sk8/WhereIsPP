import Testing
@testable import WhereIsPPCore

@Suite("MathEvaluator")
struct MathEvaluatorTests {
    @Test("Basic arithmetic and operator precedence")
    func basicArithmetic() {
        #expect(MathEvaluator.evaluate("24 * 17")?.rawValue == "408")
        #expect(MathEvaluator.evaluate("2 + 3 * 4")?.rawValue == "14")
        #expect(MathEvaluator.evaluate("(2 + 3) * 4")?.rawValue == "20")
        #expect(MathEvaluator.evaluate("5 / 2")?.rawValue == "2.5")
        #expect(MathEvaluator.evaluate("10 - 3 - 2")?.rawValue == "5")
    }

    @Test("Floating point cleanup eliminates IEEE-754 noise")
    func floatCleanup() {
        #expect(MathEvaluator.evaluate("0.1 + 0.2")?.rawValue == "0.3")
    }

    @Test("Percentages, powers, and functions")
    func advancedMath() {
        #expect(MathEvaluator.evaluate("15% of 240")?.rawValue == "36")
        #expect(MathEvaluator.evaluate("200 + 10%")?.rawValue == "220")
        #expect(MathEvaluator.evaluate("200 - 15%")?.rawValue == "170")
        #expect(MathEvaluator.evaluate("sqrt(144) + 2^3")?.rawValue == "20")
        #expect(MathEvaluator.evaluate("2(3 + 4)")?.rawValue == "14")
        #expect(MathEvaluator.evaluate("2 × 5 ÷ 2")?.rawValue == "5")
        #expect(MathEvaluator.evaluate("-2^2")?.rawValue == "-4")
    }

    @Test("Partial, invalid, and non-math input safely returns nil")
    func safeRejections() {
        #expect(MathEvaluator.evaluate("2 + ") == nil)
        #expect(MathEvaluator.evaluate("(3 *") == nil)
        #expect(MathEvaluator.evaluate("1 / 0") == nil)
        #expect(MathEvaluator.evaluate("sqrt(-1)") == nil)
        #expect(MathEvaluator.evaluate("42") == nil)
        #expect(MathEvaluator.evaluate("1Password") == nil)
        #expect(MathEvaluator.evaluate("Safari") == nil)
        #expect(MathEvaluator.evaluate("e") == nil)
    }
}
