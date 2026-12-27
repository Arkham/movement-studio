module Balance exposing (State, advance, initial, moving, sample, target)

import Lever
import Mainspring
import Profile exposing (beatsPerSecond)
import Watch.Rundown as Rundown


{-| While held, the escape wheel waits at lock number `beats` and `drift` is how
far the free swing has moved on from it, in beats.
-}
type alias State =
    { beats : Float, arc : Float, drift : Float, held : Bool }



-- Estimated losses; use the same clearance threshold on restart and rundown.


balance : Rundown.Model
balance =
    { quality = 180, minimumArc = 0.8 * Lever.lift }


target : Float -> Float
target reserve =
    Lever.amplitude * sqrt (Mainspring.driveFactor reserve)


initial : Float -> State
initial reserve =
    if reserve <= 0 then
        State 0 0 -0.5 True

    else
        State 0.5 (target reserve) 0 False



-- The startup envelope approaches its target but never exceeds it.


canStart reserve =
    target reserve > balance.minimumArc


moving : Float -> State -> Bool
moving reserve state =
    state.arc > 0 || (reserve > 0 && (not state.held || canStart reserve))


sample : State -> Lever.Sample
sample state =
    if state.held then
        Lever.held (round state.beats) (-state.arc * cos (pi * (state.beats + state.drift)))

    else
        Lever.sample (working state) state.beats



-- A powered swing always carries the fork right across.


working state =
    max (Lever.lift / 2) state.arc


build seconds goal arc =
    goal + (arc - goal) * e ^ (-1.65 * seconds)


advance : Float -> Float -> State -> ( State, Float )
advance seconds reserve state =
    if state.held then
        if canStart reserve then
            restart seconds reserve state

        else
            ( settle seconds state, reserve )

    else if reserve <= 0 then
        ( runDown seconds state, 0 )

    else
        let
            driven =
                min reserve seconds

            next =
                { state
                    | beats = state.beats + beatsPerSecond * driven
                    , arc = build driven (target (reserve - driven / 2)) state.arc
                }
        in
        if reserve >= seconds then
            ( next, reserve - driven )

        else
            ( runDown (seconds - driven) next, 0 )


runDown seconds state =
    let
        travel =
            Rundown.coast balance Profile.reference.rate seconds state.arc

        next =
            { state | beats = state.beats + beatsPerSecond * travel.seconds, arc = travel.arc }
    in
    if travel.seconds >= seconds then
        next

    else
        finishLift (seconds - travel.seconds) next



-- A tooth already in motion must reach the opposite pallet before lock.


finishLift seconds state =
    let
        count =
            toFloat (floor state.beats)

        part =
            state.beats - count

        window =
            asin (Lever.lift / 2 / working state) / pi

        finish =
            (0.5 + window - part) / beatsPerSecond
    in
    if part <= 0.5 - window then
        settle seconds { state | beats = count, drift = part, arc = working state, held = True }

    else if finish > seconds then
        { state | beats = state.beats + beatsPerSecond * seconds }

    else
        settle (seconds - max 0 finish) { state | beats = count + 1, drift = max part (0.5 + window) - 1, arc = working state, held = True }


swing seconds state =
    let
        phase =
            state.drift + beatsPerSecond * seconds
    in
    phase - 2 * toFloat (round (phase / 2))


settle seconds state =
    let
        arc =
            state.arc * e ^ (-2.4 * seconds)
    in
    if arc < degrees 0.35 then
        -- At rest the roller jewel holds the fork midway between its banks.
        { state | arc = 0, drift = -0.5 }

    else
        { state | arc = arc, drift = swing seconds state }



-- The wheel is picked up again only when the balance returns to the side it was
-- locked on, with enough swing to carry the fork across.


restart seconds reserve state =
    let
        wait =
            (if state.drift < -1.0e-9 then
                -state.drift

             else
                2 - state.drift
            )
                / beatsPerSecond

        goal =
            target reserve
    in
    if seconds < wait then
        ( { state | arc = build seconds goal state.arc, drift = swing seconds state }, reserve )

    else
        let
            arc =
                build wait goal state.arc
        in
        advance (seconds - wait) reserve { state | arc = arc, drift = 0, held = not (Rundown.canUnlock balance (arc * arc)) }
