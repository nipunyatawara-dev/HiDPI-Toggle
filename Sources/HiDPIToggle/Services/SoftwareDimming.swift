import CoreGraphics

struct SoftwareDimming: Sendable {
    let redMin: CGGammaValue
    let redMax: CGGammaValue
    let redGamma: CGGammaValue
    let greenMin: CGGammaValue
    let greenMax: CGGammaValue
    let greenGamma: CGGammaValue
    let blueMin: CGGammaValue
    let blueMax: CGGammaValue
    let blueGamma: CGGammaValue

    func apply(to displayID: CGDirectDisplayID, brightness: Double) -> CGError {
        let scale = CGGammaValue(min(max(brightness, DisplayPreferences.minimumDimming), 1))
        return CGSetDisplayTransferByFormula(
            displayID,
            redMin * scale, redMax * scale, redGamma,
            greenMin * scale, greenMax * scale, greenGamma,
            blueMin * scale, blueMax * scale, blueGamma
        )
    }

    static func capture(_ displayID: CGDirectDisplayID) -> SoftwareDimming? {
        var redMin: CGGammaValue = 0
        var redMax: CGGammaValue = 0
        var redGamma: CGGammaValue = 0
        var greenMin: CGGammaValue = 0
        var greenMax: CGGammaValue = 0
        var greenGamma: CGGammaValue = 0
        var blueMin: CGGammaValue = 0
        var blueMax: CGGammaValue = 0
        var blueGamma: CGGammaValue = 0
        guard CGGetDisplayTransferByFormula(
            displayID,
            &redMin, &redMax, &redGamma,
            &greenMin, &greenMax, &greenGamma,
            &blueMin, &blueMax, &blueGamma
        ) == .success else {
            return nil
        }

        return SoftwareDimming(
            redMin: redMin, redMax: redMax, redGamma: redGamma,
            greenMin: greenMin, greenMax: greenMax, greenGamma: greenGamma,
            blueMin: blueMin, blueMax: blueMax, blueGamma: blueGamma
        )
    }
}
