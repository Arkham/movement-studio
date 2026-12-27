module Bench exposing (Msg(..), State, initial, panel, phaseName, picker, sample, scope, scrubber, update)

import Html exposing (..)
import Html.Attributes exposing (..)
import Lever
import Profile
import Studio.Escapement as Study
import Studio.Format as Format
import Studio.Picker as Picker
import Studio.Timing as Timing exposing (Crossing)
import Watch.Lever as Motion exposing (Phase(..))


type alias State =
    { beats : Float
    , playing : Bool
    , speed : Float
    , expanded : Bool
    , measuring : Bool
    , lens : String
    , labels : Bool
    , amplitude : Float
    , trim : Float
    , rest : Float
    , history : List Crossing
    }


initial : State
initial =
    State 0.45 True 1 True False "Full assembly" True (Lever.amplitude * 180 / pi) 0 0 []


type Msg
    = Tick Float
    | Play
    | Next
    | Scrub Float
    | Jump Float
    | Speed Float
    | Lens String
    | Labels
    | Timing Bool
    | Measure
    | AdjustRate Float Float
    | Amplitude Float


phaseName s =
    Study.phaseName (sample s).phase


lenses =
    [ "Full assembly", "Balance complete", "Hairspring", "Roller jewel", "Pallet stones" ]


sample s =
    Lever.sample (degrees s.amplitude) s.beats


position s =
    Motion.studyPosition Lever.lift (degrees s.amplitude) s.beats


crossing : State -> Int -> Crossing
crossing s half =
    let
        arc =
            Basics.max (Lever.lift / 2 + 0.01) (degrees s.amplitude)

        direction =
            if modBy 2 half == 0 then
                -1

            else
                1

        rest =
            degrees s.rest

        period =
            1 / (1 + s.trim / 86400)

        entry =
            acos (clamp -1 1 ((Lever.lift / 2 - direction * rest) / arc)) / pi

        exit =
            acos (clamp -1 1 ((-Lever.lift / 2 - direction * rest) / arc)) / pi
    in
    { period = period, pickup = period * entry, lift = period * (exit - entry) }


record : Float -> Float -> State -> List Crossing
record before after s =
    let
        first =
            floor before

        last =
            floor after
    in
    if last <= first then
        s.history

    else
        List.range (first + 1) last
            |> List.foldl (\half acc -> crossing s half :: acc) s.history
            |> List.take 64


update event s =
    let
        arc =
            degrees s.amplitude

        n =
            toFloat (floor s.beats)

        at t =
            { s | playing = False, beats = Lever.studyTime arc t, history = [] }
    in
    case event of
        Tick delta ->
            let
                elapsed =
                    Basics.min delta 100 * s.speed / 1000

                beats =
                    if s.expanded then
                        Lever.studyTime arc (position s + elapsed / Motion.studySeconds)

                    else
                        s.beats + Profile.beatsPerSecond * (1 + s.trim / 86400) * elapsed
            in
            { s
                | beats = beats
                , history =
                    if s.measuring then
                        record s.beats beats s

                    else
                        s.history
            }

        Play ->
            { s | playing = not s.playing }

        Next ->
            at (n + Study.nextPhase (position s))

        Scrub v ->
            let
                t =
                    2 * toFloat (floor (s.beats / 2)) + v
            in
            if s.expanded then
                at t

            else
                { s | playing = False, beats = t, history = [] }

        Jump v ->
            at (n + v)

        Speed v ->
            { s | speed = v }

        Timing expanded ->
            { s | expanded = expanded, measuring = False, history = [] }

        Measure ->
            { s | expanded = False, measuring = True, playing = True, history = [] }

        AdjustRate trim rest ->
            { s | trim = clamp -90 90 trim, rest = clamp -2 2 rest, history = [] }

        Lens v ->
            { s | lens = v }

        Labels ->
            { s | labels = not s.labels }

        Amplitude v ->
            { s | amplitude = v, history = [] }


scope : State -> Html msg
scope s =
    if s.measuring then
        Timing.scope
            { rate = Profile.reference.rate
            , lift = Lever.lift
            , stalled = False
            , half = floor s.beats
            , history = s.history
            }

    else
        text ""


panel s =
    let
        current =
            sample s

        explanation =
            case current.phase of
                Free ->
                    "The balance swings freely. One pallet stone holds the wheel while the roller jewel approaches the fork."

                Unlock ->
                    "The roller jewel turns the fork. The locked tooth recoils slightly before it clears the locking face."

                Impulse ->
                    "The tooth slides across the stone and drives the fork. The horns pass that impulse to the roller jewel."

                Drop ->
                    "The escape wheel advances freely until the opposite stone catches the next tooth."

                Locked ->
                    "The opposite pallet holds the wheel. One beat has advanced the 15-tooth wheel by half a tooth."
    in
    Study.panel
        { labels = s.labels
        , toggleLabels = Labels
        , lenses = List.map (\name -> ( name, name == s.lens, Lens name )) lenses
        , timing =
            [ ( "Lift study", s.expanded, Timing True )
            , ( Format.frequency Profile.reference.rate, not s.expanded && not s.measuring, Timing False )
            , ( "Scope", s.measuring, Measure )
            ]
        , sample = current
        , amplitude = degrees s.amplitude
        , advance = degrees (12 * (current.release - toFloat (floor s.beats)))
        , limits = ( 120, 320 )
        , adjust = Amplitude
        }
        (if s.measuring then
            [ Timing.panel
                { trim = s.trim
                , offset = s.rest
                , adjust = AdjustRate
                , extra =
                    [ p [ class "desc" ] [ text "Simulated lift crossings at the chosen amplitude, rate trim and beat offset." ] ]
                }
            ]

         else
            [ Study.phases current.phase Jump
            , div [ class "desc" ] [ text explanation ]
            , p [ class "desc" ]
                [ text
                    (if s.lens == "Balance complete" then
                        "Flip to compare the spring and split collet with the double roller underneath. The stud and curb pins stay fixed while the staff turns."

                     else
                        "Kinematic study. The lift view slows the contact interval. Amplitude is prescribed, not measured."
                    )
                ]
            ]
        )


picker s =
    Picker.view "Focus" Lens s.lens [ ( "", List.map (\name -> ( name, name )) lenses ) ]


scrubber s =
    Study.scrubber
        (if s.expanded then
            position s

         else
            s.beats
        )
        Scrub
