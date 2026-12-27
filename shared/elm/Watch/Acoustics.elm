module Watch.Acoustics exposing (Hit, State, Swing, contacts, initial, play, toggle)

import Json.Encode as E


type alias State =
    { enabled : Bool, queue : E.Value }


initial : State
initial =
    { enabled = False, queue = E.object [ ( "events", E.list identity [] ) ] }


toggle : State -> State
toggle s =
    { initial | enabled = not s.enabled }


type alias Hit =
    { clip : Int, delay : Float, gain : Float }


type alias Swing =
    { beats : Float, stroke : Float }


{-| The fork moves only during lift. Use stroke to detect contacts, but
time them in balance phase so a slow frame doesn't stretch a tick.
-}
contacts : Float -> { lift : Float, arc : Float, strength : Float, powered : Bool } -> Swing -> Swing -> List Hit
contacts seconds voice before after =
    let
        window =
            asin (min 1 (voice.lift / (2 * voice.arc))) / pi

        strike half index phase volume =
            let
                t =
                    toFloat half + phase

                beat =
                    toFloat half + 0.5 + (2 * phase - 1) * window
            in
            if before.stroke < t && t <= after.stroke then
                Just
                    { clip = 3 * modBy 2 half + index
                    , delay = seconds * clamp 0 1 ((beat - before.beats) / (after.beats - before.beats))
                    , gain = clamp 0.16 1 voice.strength * volume
                    }

            else
                Nothing

        impacts half =
            List.filterMap identity
                [ strike half 0 0.01 0.18
                , strike half
                    1
                    0.14
                    (if voice.powered then
                        0.135

                     else
                        0.025
                    )
                , strike half 2 0.9999 0.29
                ]
    in
    if seconds <= 0 || after.beats <= before.beats || after.stroke <= before.stroke then
        []

    else
        List.concatMap impacts (List.range (floor before.stroke) (floor after.stroke))


play : List Hit -> State -> State
play hits sound =
    if not sound.enabled || List.isEmpty hits then
        sound

    else
        let
            encode hit =
                E.object [ ( "clip", E.int hit.clip ), ( "delay", E.float hit.delay ), ( "gain", E.float hit.gain ) ]
        in
        { sound | queue = E.object [ ( "events", E.list encode hits ) ] }
