module Mainspring exposing
    ( barrelInnerRadiusMm
    , barrelTorqueNm
    , compute
    , driveFactor
    , pack
    , packRadius
    , reserveSeconds
    , seiko7009
    , torqueCurve
    )

{-| First-principles horological mainspring & barrel physics for the Seiko 7009A.

Dimensions follow the published Seiko 7009 / 7S26 automatic mainspring
(`0.95 mm × 0.115 mm × 380 mm` in a `Ø 10.3 mm` inner barrel) wound in
Seiko's Co-Ni-Cr-Mo alloy (SPRON 100 / Nivaflex class) with a slipping bridle.

-}

import Geometry exposing (eased)
import Profile
import Train
import Watch.Mainspring as Spring exposing (arborRadiusMm, plateauTorqueNm, unwoundTurns, woundTurns)


type alias Spec =
    Spring.Spec { bridleSlipFactor : Float }


seiko7009 : Spec
seiko7009 =
    { youngsModulusGPa = 220.0
    , heightMm = 0.95
    , thicknessMm = 0.115
    , lengthMm = 380.0
    , barrelInnerDiameterMm = 10.3
    , arborDiameterMm = 3.4
    , bridleSlipFactor = 0.94
    , trainEfficiency = 0.36
    , escapementEfficiency = 0.68
    }


barrelInnerRadiusMm =
    Spring.barrelInnerRadiusMm


type alias Pack =
    { inner : Float, pitch : Float, turns : Float, opening : Float, transfer : Float }


{-| A smooth exchange between two packs leaves free space for the ribbon.
Solve L = 2π ∫ r(n) dn for turn count, neglecting the small radial slope.
One captive turn at each end accommodates the hook and bridle.
-}
pack : Spec -> Float -> Pack
pack spec reserve =
    let
        fraction =
            0.075 + 0.85 * clamp 0 1 reserve

        inner =
            arborRadiusMm spec + spec.thicknessMm / 2 + 0.008

        outer =
            barrelInnerRadiusMm spec - 0.14

        pitch =
            spec.thicknessMm + 0.008

        start =
            inner + 0.04

        a =
            outer - fraction * (outer - start)

        b =
            pitch * (fraction - 0.5)

        length =
            spec.lengthMm / (2 * pi)

        turns =
            2 * length / (a + sqrt (a * a + 4 * b * length))
    in
    { inner = inner, pitch = pitch, turns = turns, opening = outer - start - pitch * turns, transfer = fraction * turns }


packRadius : Pack -> Float -> Float
packRadius packing n =
    packing.inner
        + n
        * packing.pitch
        + 0.04
        * eased n
        + packing.opening
        * eased ((n - packing.transfer) / 1.15 + 0.5)
        + 0.05
        * eased (1 + 2 * (n - packing.turns))


{-| Usable working turns between full unwind and slipping-bridle threshold.
-}
usableTurns : Spec -> Float
usableTurns spec =
    max 0 ((woundTurns spec - unwoundTurns spec) * spec.bridleSlipFactor)


{-| Barrel-to-center gear ratio (`84 / 14 = 6.0` hours per barrel revolution).
-}
hoursPerBarrelTurn : Float
hoursPerBarrelTurn =
    toFloat Train.barrel.wheel / toFloat Train.barrel.pinion


{-| Total going-train step-up ratio from barrel to escape wheel:
`(84/14) × (64/10) × (75/8) × (84/7) = 4,320 : 1`.
-}
totalTrainRatio : Float
totalTrainRatio =
    let
        f4 =
            Train.fourth Profile.reference.rate
    in
    (toFloat Train.barrel.wheel / toFloat Train.barrel.pinion)
        * (toFloat Train.center.wheel / toFloat Train.center.pinion)
        * (toFloat Train.third.wheel / toFloat Train.third.pinion)
        * (toFloat f4.wheel / toFloat f4.pinion)


{-| Full power reserve in seconds derived directly from spring geometry & gear ratio.
-}
reserveSeconds : Spec -> Float
reserveSeconds spec =
    usableTurns spec * hoursPerBarrelTurn * 3600.0


{-| Realistic S-curved automatic mainspring normalized torque curve as a function
of fractional wind `u ∈ [0, 1]`.

  - Rapid rise over the first ~15% of wind as coils pull off the barrel wall
  - Flat horological plateau across `15%–92%` (thanks to reverse S-temper)
  - Slight final rise capped cleanly at `1.05` when the slipping bridle yields

-}
torqueCurve : Float -> Float
torqueCurve rawU =
    let
        u =
            clamp 0 1 rawU
    in
    if u <= 0 then
        0

    else if u < 0.12 then
        0.96 * sqrt (u / 0.12)

    else if u < 0.92 then
        0.96 + 0.05 * ((u - 0.12) / 0.8)

    else
        1.01 + 0.03 * ((u - 0.92) / 0.08)


{-| Fraction of the full wind left at the given remaining reserve (seconds).
-}
windFraction : Spec -> Float -> Float
windFraction spec reserveSec =
    let
        cap =
            reserveSeconds spec
    in
    if cap > 0 then
        clamp 0 1 (reserveSec / cap)

    else
        0


{-| Instantaneous barrel torque in N·m at the given remaining reserve (seconds).
-}
barrelTorqueNm : Spec -> Float -> Float
barrelTorqueNm spec reserveSec =
    plateauTorqueNm spec * driveFactor spec reserveSec


{-| Normalized drive factor (`1.0` on plateau, falling smoothly near empty)
consumed by `Dynamics.elm` for the balance oscillator.
-}
driveFactor : Spec -> Float -> Float
driveFactor spec reserveSec =
    torqueCurve (windFraction spec reserveSec)


{-| Physical telemetry for the barrel & mainspring at `reserveSec`.
-}
compute : Spec -> Float -> Spring.StateMetrics
compute spec reserveSec =
    let
        turns =
            usableTurns spec
    in
    Spring.metrics spec
        { ratio = totalTrainRatio, capacity = reserveSeconds spec, usable = turns, current = windFraction spec reserveSec * turns, drive = driveFactor spec reserveSec, teeth = 15 }
