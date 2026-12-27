module Watch.Mainspring exposing (Spec, StateMetrics, arborRadiusMm, barrelInnerRadiusMm, metrics, plateauTorqueNm, unwoundTurns, woundTurns)


type alias Spec extra =
    { extra
        | youngsModulusGPa : Float
        , heightMm : Float
        , thicknessMm : Float
        , lengthMm : Float
        , barrelInnerDiameterMm : Float
        , arborDiameterMm : Float
        , trainEfficiency : Float
        , escapementEfficiency : Float
    }


type alias StateMetrics =
    { usableTurns : Float
    , currentTurns : Float
    , reserveHours : Float
    , plateauTorqueMNm : Float
    , currentTorqueMNm : Float
    , escapeEnergyPerBeatNJ : Float
    , balanceEnergyPerBeatNJ : Float
    }


barrelInnerRadiusMm : Spec a -> Float
barrelInnerRadiusMm spec =
    spec.barrelInnerDiameterMm / 2


arborRadiusMm : Spec a -> Float
arborRadiusMm spec =
    spec.arborDiameterMm / 2


{-| Cross-sectional second moment of area `I = h · t³ / 12` (in m⁴).
-}
secondMomentM4 : Spec a -> Float
secondMomentM4 spec =
    let
        h =
            spec.heightMm * 1.0e-3

        t =
            spec.thicknessMm * 1.0e-3
    in
    h * (t ^ 3) / 12.0


{-| Turns packed tightly around the barrel arbor when fully wound.
-}
woundTurns : Spec a -> Float
woundTurns spec =
    let
        ra =
            arborRadiusMm spec

        rOuter =
            sqrt (ra ^ 2 + spec.lengthMm * spec.thicknessMm / pi)
    in
    (rOuter - ra) / spec.thicknessMm


{-| Turns expanded tightly against the inner barrel wall when unwound.
-}
unwoundTurns : Spec a -> Float
unwoundTurns spec =
    let
        rb =
            barrelInnerRadiusMm spec

        rInner =
            sqrt (max 0 (rb ^ 2 - spec.lengthMm * spec.thicknessMm / pi))
    in
    (rb - rInner) / spec.thicknessMm


{-| Nominal plateau torque `M = E · I · (2π · N_usable) / L` (in N·m).
-}
plateauTorqueNm : Spec a -> Float
plateauTorqueNm spec =
    let
        ePa =
            spec.youngsModulusGPa * 1.0e9

        lM =
            spec.lengthMm * 1.0e-3

        nRaw =
            woundTurns spec - unwoundTurns spec
    in
    ePa * secondMomentM4 spec * (2 * pi * nRaw) / lM


metrics : Spec a -> { ratio : Float, capacity : Float, usable : Float, current : Float, drive : Float, teeth : Int } -> StateMetrics
metrics spec train =
    let
        plateau =
            plateauTorqueNm spec

        torque =
            plateau * train.drive

        escapeEnergy =
            torque * spec.trainEfficiency / train.ratio * (pi / toFloat train.teeth)
    in
    { usableTurns = train.usable
    , currentTurns = train.current
    , reserveHours = train.capacity / 3600
    , plateauTorqueMNm = plateau * 1000
    , currentTorqueMNm = torque * 1000
    , escapeEnergyPerBeatNJ = escapeEnergy * 1.0e9
    , balanceEnergyPerBeatNJ = escapeEnergy * spec.escapementEfficiency * 1.0e9
    }
