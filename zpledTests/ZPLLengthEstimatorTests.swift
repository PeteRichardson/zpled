import Foundation
import Testing
@testable import zpled

struct ZPLLengthEstimatorTests {
    private func height(_ zpl: String) -> Int {
        ZPLLengthEstimator(zpl: zpl).estimateHeightDots()
    }

    @Test func textBottomIsFieldOriginPlusFontHeight() {
        #expect(height("^XA^FO20,70^A0N,80,80^FDZPL Editor^FS^XZ") == 150)
    }

    @Test func lowestFieldSetsTheHeight() {
        let zpl = "^XA^FO20,40^A0N,80,80^FDOne^FS^FO20,120^A0N,80,80^FDTwo^FS^XZ"
        #expect(height(zpl) == 200)
    }

    @Test(arguments: [
        ("^A0N,30,30", 30),  // font and orientation
        ("^ADN,36,20", 36),
        ("^A0,60", 60),      // font only: the font name is not the height
    ])
    func fontCommandSetsTextHeight(font: String, expected: Int) {
        #expect(height("^XA\(font)^FO0,0^FDx^FS^XZ") == expected)
    }

    @Test func fontWithoutHeightKeepsTheDefault() {
        #expect(height("^XA^A0N^FO0,0^FDx^FS^XZ") == ZPLLengthEstimator.Config().defaultFontHeight)
    }

    @Test func changeFontSetsTextHeight() {
        #expect(height("^XA^CFD,36,20^FO50,240^FDTotal^FS^XZ") == 276)
    }

    @Test func lineBreaksInFieldDataAddLines() {
        // Two lines of 30 dots and one 2-dot gap.
        #expect(height(#"^XA^A0N,30,30^FO0,0^FDone\&two^FS^XZ"#) == 62)
    }

    @Test func graphicBoxAndBarcodeUseTheirHeight() {
        #expect(height("^XA^FO0,100^GB200,50,2^FS^XZ") == 150)
        #expect(height("^XA^FO0,100^BCN,80^FD123^FS^XZ") >= 180)
    }

    @Test func labelHomeMovesFields() {
        #expect(height("^XA^LH0,100^FO0,0^A0N,30,30^FDx^FS^XZ") == 130)
    }

    @Test func explicitLengthWinsWhenLarger() {
        #expect(height("^XA^LL530^FO0,0^A0N,30,30^FDx^FS^XZ") == 530)
        #expect(height("^XA^LL10^FO0,100^A0N,30,30^FDx^FS^XZ") == 130)
    }

    @Test func emptyZPLHasNoHeight() {
        #expect(height("") == 0)
        #expect(height("^XA^XZ") == 0)
    }

    @Test func caretInsideFieldDataDoesNotEndTheField() {
        #expect(height("^XA^FO0,0^A0N,30,30^FDa^b^FS^XZ") == 30)
    }
}

struct LabelSpecFittingTests {
    @Test func fittedSpecTakesTheHeightOfTheContentAndMargin() {
        let spec = LabelSpec.zd620_4in.fitted(to: "^XA^FO20,70^A0N,80,80^FDZPL Editor^FS^XZ")
        #expect(spec.heightMM == (150.0 + 37.0) / 300.0 * 25.4)
        #expect(spec.widthMM == LabelSpec.zd620_4in.widthMM)
        #expect(spec.density == .dpmm12)
    }

    @Test func specWithoutContentKeepsItsHeight() {
        #expect(LabelSpec.zd620_4in.fitted(to: "^XA^XZ") == .zd620_4in)
    }

    @Test(arguments: [(152, Density.dpmm6), (203, .dpmm8), (300, .dpmm12), (600, .dpmm24)])
    func densityAndDPIConvertBothWays(dpi: Int, density: Density) {
        #expect(Density(dpi: dpi) == density)
        #expect(density.dpi == dpi)
    }

    @Test func unknownDPIHasNoDensity() {
        #expect(Density(dpi: 150) == nil)
    }
}

struct ZPLForPrintingTests {
    private let oneLine = "^XA\n^FO20,70^A0N,80,80^FDZPL Editor^FS\n^XZ"

    @Test func addsPaperWidthAndLengthWithMargin() {
        // 4" at 300 dpi is 1200 dots. 150 dots of content + 1/8" (37 dots).
        #expect(LabelSpec.zd620_4in.zplForPrinting(oneLine) == "^XA^PW1200^LL187\n^FO20,70^A0N,80,80^FDZPL Editor^FS\n^XZ")
    }

    @Test func marginAndWidthFollowTheDPI() {
        // 2" at 203 dpi is 406 dots. 1/8" at 203 dpi is 25 dots.
        #expect(LabelSpec.zd620_2x1.zplForPrinting(oneLine).hasPrefix("^XA^PW406^LL175\n"))
    }

    @Test func keepsTheAuthorsWidthAndLength() {
        let zpl = "^xa^pw812^ll99^FO0,0^FDx^FS^xz"
        #expect(LabelSpec.zd620_4in.zplForPrinting(zpl) == zpl)
    }

    @Test func addsOnlyWhatIsMissing() {
        #expect(LabelSpec.zd620_4in.zplForPrinting("^XA^LL530^FO0,0^FDx^FS^XZ").hasPrefix("^XA^PW1200^LL530"))
        #expect(LabelSpec.zd620_4in.zplForPrinting("^XA^PW800^FO0,0^A0N,30,30^FDx^FS^XZ").hasPrefix("^XA^LL67^PW800"))
    }

    @Test func labelWithoutContentGetsOnlyTheWidth() {
        #expect(LabelSpec.zd620_4in.zplForPrinting("^XA^XZ") == "^XA^PW1200^XZ")
    }

    @Test func textWithoutFormatStartIsUnchanged() {
        #expect(LabelSpec.zd620_4in.zplForPrinting("") == "")
        #expect(LabelSpec.zd620_4in.zplForPrinting("^FO0,0^FDx^FS") == "^FO0,0^FDx^FS")
    }

    @Test func explicitLengthIsNotIncreasedByTheMargin() {
        let estimator = ZPLLengthEstimator(zpl: "^XA^LL530^FO0,0^A0N,30,30^FDx^FS^XZ", config: .init(bottomMargin: 37))
        #expect(estimator.estimateHeightDots() == 530)
    }
}
