module Mainspring exposing (Pack, capacity, compute, coreRadius, driveFactor, nominal, packing, phase, radiusAt, secondsPerTurn, thickness, turns)

import Gearing
import Watch.Mainspring as Spring exposing (arborRadiusMm, barrelInnerRadiusMm)



-- The rated reserve limits useful travel before the mathematical coil limits.


capacity =
    46 * 3600


secondsPerTurn =
    3600 * toFloat Gearing.barrel.input.n / toFloat Gearing.barrel.output.n


turns seconds =
    seconds / secondsPerTurn



-- Fitted strip dimensions, not measured replacement stock.


thickness =
    0.17


coreRadius =
    1.65


phase =
    -0.36


estimated : Spring.Spec {}
estimated =
    { youngsModulusGPa = 200.0
    , heightMm = 1.34
    , thicknessMm = thickness
    , lengthMm = 440
    , barrelInnerDiameterMm = 15.42
    , arborDiameterMm = coreRadius * 2
    , trainEfficiency = 0.36
    , escapementEfficiency = 0.68
    }


type alias Pack =
    { turns : Float, inner : Float, pitch : Float, gap : Float, transfer : Float, span : Float, phase : Float }


eased value =
    let
        u =
            clamp 0 1 value
    in
    u * u * (3 - 2 * u)



-- The two ends stay at fixed radii. Solve the ribbon length integral
-- for the transfer point between the pack on the core and the pack at the wall.


packing seconds =
    let
        spec =
            estimated

        inner =
            arborRadiusMm spec + spec.thicknessMm / 2 + 0.017

        outer =
            barrelInnerRadiusMm spec - spec.thicknessMm / 2 - 0.03

        pitch =
            spec.thicknessMm + 0.015

        count =
            12 + turns seconds

        gap =
            outer - inner - count * pitch

        transfer =
            (outer * count - pitch * count * count / 2 - spec.lengthMm / (2 * pi)) / gap
    in
    Pack count inner pitch gap transfer 1.65 phase


nominal =
    packing 0


radiusAt pack n =
    pack.inner + n * pack.pitch + pack.gap * eased ((n - pack.transfer) / pack.span + 0.5)


totalTrainRatio =
    let
        ratio p =
            toFloat p.input.n / toFloat p.output.n
    in
    List.product (List.map ratio [ Gearing.barrel, Gearing.centre, Gearing.third, Gearing.fourth ])



-- Illustrative manual-wind torque, not a measured spring curve.


driveFactor seconds =
    let
        u =
            clamp 0 1 (seconds / capacity)
    in
    if u < 0.12 then
        0.94 * sqrt (u / 0.12)

    else
        0.94 + 0.08 * u + 0.16 * eased ((u - 0.8) / 0.2)


compute : Float -> Spring.StateMetrics
compute reserveSec =
    Spring.metrics estimated
        { ratio = totalTrainRatio, capacity = capacity, usable = turns capacity, current = turns reserveSec, drive = driveFactor reserveSec, teeth = 15 }
