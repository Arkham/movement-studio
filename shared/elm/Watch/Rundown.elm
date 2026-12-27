module Watch.Rundown exposing (Model, canUnlock, coast, damping)

{-| A balance can keep unlocking the train after the last powered impulse.
The engaged pallets then cost energy on every pass without returning work.
Angles are radians; phase advances by pi per beat.
-}

import Watch.Timebase as Timebase


type alias Model =
    { quality : Float, minimumArc : Float }


canUnlock : Model -> Float -> Bool
canUnlock model squaredArc =
    squaredArc >= model.minimumArc ^ 2



-- Estimated loss multiplier for unlocking against a spent train.


coastingLoss model =
    12 / (2 * model.quality)


damping : Model -> Float -> Float -> { normal : Float, coasting : Float }
damping model drag phase =
    let
        span =
            phase * drag
    in
    { normal = e ^ (-span / (2 * model.quality))
    , coasting = e ^ (-span * coastingLoss model)
    }


{-| Solve the same damping envelope directly for a phase-driven balance.
Split at the unlock limit so a long frame cannot release extra teeth.
-}
coast : Model -> Int -> Float -> Float -> { seconds : Float, arc : Float }
coast model rate seconds arc =
    let
        loss =
            Timebase.angularSpeed rate * coastingLoss model

        next =
            arc * e ^ (-seconds * loss)
    in
    if canUnlock model (next * next) then
        { seconds = seconds, arc = next }

    else if arc <= model.minimumArc then
        { seconds = 0, arc = arc }

    else
        { seconds = logBase e (arc / model.minimumArc) / loss, arc = model.minimumArc }
