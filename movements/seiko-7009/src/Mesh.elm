module Mesh exposing (Msg, State, initial, overlay, panel, picker, stage, update)

import AutomaticSubsystem
import Cycloid
import Geometry exposing (..)
import Html.Attributes as A
import Html.Events exposing (on, preventDefaultOn)
import Html.Lazy exposing (lazy2)
import Json.Decode as D
import Json.Encode as E
import Layout
import Profile exposing (Profile)
import Shaders
import Studio.Meshing as Study
import Studio.Ui exposing (onDrag)
import Train exposing (Pair)
import TrainSubsystem
import Wheel


type alias State =
    Study.State Pair E.Value


type alias Msg =
    Study.Msg Pair


study name left right pair =
    Study.Study name left right pair pair.wheel pair.pinion


escapeStudy : Profile -> Study.Study Pair
escapeStudy p =
    study "Fourth → escape" "Fourth wheel" "Escape pinion" (Train.fourth p.rate)


studies : Profile -> List (Study.Study Pair)
studies p =
    [ study "Barrel → center" "Barrel" "Center pinion" Train.barrel
    , study "Center → third" "Center wheel" "Third pinion" Train.center
    , study "Third → fourth" "Third wheel" "Fourth pinion" Train.third
    , escapeStudy p
    , study "Cannon → minute" "Cannon pinion" "Minute wheel" Train.cannon
    , study "Minute → hour" "Minute pinion" "Hour wheel" Train.hour
    , study "Hour → calendar" "Hour wheel" "Intermediate wheel" Train.calendar
    , study "Calendar → date" "Intermediate pinion" "Date driver" Train.dateWheel
    , study "Rotor → reduction" "Rotor pinion" "First reduction" Train.automatic
    , study "Reduction → ratchet" "Second reduction" "Ratchet wheel" Train.winding
    ]


initial p =
    Study.initial world (escapeStudy p)


update =
    Study.update world


geometry pair =
    { input = Cycloid.dimensions pair.wheel pair.pinion
    , output = Cycloid.dimensions pair.pinion pair.wheel
    , locking = pair == Train.winding
    }


overlay v state =
    Study.overlay v state (geometry state.study.pair)


picker p state =
    lazy2 gearPicker p state.study


gearPicker p =
    Study.picker (studies p)


panel p state =
    lazy2 gearPanel p state.study


gearPanel p current =
    let
        pair =
            current.pair
    in
    Study.panel (studies p) current (geometry pair) (Train.moduleSize pair * p.diameter / 20) "Estimated profiles, not factory dimensions."



-- The loupe and movement share the same profiles. A unit in this view is one module.


world : Pair -> E.Value
world pair =
    let
        left =
            toFloat pair.wheel / 2

        right =
            toFloat pair.pinion / 2

        dark =
            ( 0x001B1E25, 0 )

        steel =
            ( 0x00C5CBD3, 1 )

        brass =
            ( 0x00E9AF4E, 1 )

        highlight =
            ( 0x00FFE3A1, 2 )

        iron =
            ( 0x00666F7E, 1 )

        blue =
            ( 0x001D4681, 1 )

        ringLine r w z mat =
            insetPlate 0.01 0.003 mat (circle r) [ circle (r - w) ] |> List.singleton |> at 0 0 z

        hub r =
            let
                s =
                    min 2.72 (r * 0.48)
            in
            [ ring 0 0 0 s 0.09 iron (s * 0.9)
            , disc 0 0 0 (s * 0.91) 0.12 dark
            , disc 0 0 0.13 (s * 0.82) 0.19 brass
            , disc 0 0 0.34 (s * 0.715) 0.04 rubyEdge
            , disc 0 0 0.39 (s * 0.64) 0.1 ruby
            , ringLine (s * 0.5) 0.045 0.53 rubyGlint
            , disc 0 0 0.53 (s * 0.37) 0.11 dark
            , disc 0 0 0.66 (s * 0.29) 0.09 steel
            , disc 0 0 0.77 (s * 0.19) 0.05 blue
            ]

        gearGroup name x r n mate gold =
            let
                mat =
                    if gold then
                        brass

                    else
                        steel

                edge =
                    if gold then
                        highlight

                    else
                        steel

                recessed =
                    if gold then
                        ( 0x00946127, 1 )

                    else
                        iron

                holes =
                    if n /= pair.wheel then
                        []

                    else if pair == Train.center then
                        Wheel.windows Wheel.center r

                    else if pair == Train.third then
                        Wheel.windows Wheel.third r

                    else if pair.offset == Layout.escape then
                        Wheel.windows Wheel.fourth r

                    else
                        []

                body =
                    let
                        ratchet =
                            let
                                mm =
                                    Train.moduleSize Train.winding * 1.37
                            in
                            List.map (\( u, v ) -> ( u / mm, v / mm )) TrainSubsystem.ratchetTeeth

                        blank =
                            if pair /= Train.winding then
                                Wheel.cut n mate r 1.4 mat holes

                            else if n == pair.wheel then
                                insetPlate 1.4 0.038 mat (AutomaticSubsystem.reductionPinion r) []

                            else
                                insetPlate 1.4 0.038 mat ratchet []
                    in
                    at 0 0 -1.4 [ blank ]

                turning =
                    if r > 6 then
                        [ ringLine (r - 1.52) 0.04 0.013 recessed, ringLine (r - 1.61) 0.045 0.014 edge ]

                    else
                        []

                ticks =
                    if n < 25 then
                        []

                    else
                        repeat n
                            (\a i ->
                                radial (r - 1.83)
                                    a
                                    [ bar 0
                                        0
                                        0.017
                                        (if modBy 4 i == 0 then
                                            0.24

                                         else
                                            0.115
                                        )
                                        0.025
                                        0.012
                                        recessed
                                        0
                                    ]
                            )

                windows =
                    if not (List.isEmpty holes) then
                        Wheel.face r 0.012 recessed edge

                    else
                        []

                recesses =
                    if r < 3.9 || not (List.isEmpty holes) || pair == Train.barrel then
                        []

                    else
                        repeat 6 (\a _ -> radial (r * 0.58) a [ disc 0 0 0.01 0.32 0.018 iron, disc 0 0 0.04 0.25 0.015 dark, disc 0 0 0.066 0.17 0.012 blue ])
            in
            pivot name x (body :: turning ++ ticks ++ windows ++ recesses ++ hub r)

        pivot name x items =
            group name x 0 0 0 0 items

        layer =
            E.object
                [ ( "id", E.string "mesh" )
                , ( "offset", E.float 0 )
                , ( "children"
                  , E.list identity
                        [ gearGroup "input" -left left pair.wheel pair.pinion (left >= right && pair /= Train.barrel)
                        , gearGroup "output" right right pair.pinion pair.wheel (left < right)
                        ]
                  )
                ]
    in
    E.object [ ( "programs", Shaders.programs ), ( "layers", E.list identity [ layer ] ) ]


stage v state =
    let
        pair =
            state.study.pair

        size =
            Study.layout v state

        angleA =
            (state.cycles * pi - (pi / 4 - 0.003)) / size.left

        angleB =
            if pair == Train.winding then
                let
                    ( dx, dy ) =
                        pair.offset
                in
                Train.mesh Train.barrel 0 - atan2 dy dx - (angleA - AutomaticSubsystem.reductionPhase) * size.left / size.right

            else
                Train.mesh { pair | offset = ( 1, 0 ) } angleA

        pose =
            E.object [ ( "angles", E.object [ ( "input", E.float angleA ), ( "output", E.float angleB ) ] ) ]

        frame =
            E.object
                [ ( "pose", pose )
                , ( "rotation", vec [ size.tilt, 0, 0 ] )
                , ( "position", vec [ (size.x - v.width / 2) / size.unit, (v.height / 2 - size.y) / size.unit, 0 ] )
                , ( "width", E.float (v.width / size.unit) )
                , ( "height", E.float (v.height / size.unit) )
                , ( "spacing", E.float 0 )
                , ( "hidden", E.list E.string [] )
                ]
    in
    [ A.property "world" state.world
    , A.property "frame" frame
    , on "pick" (D.field "detail" (D.map3 Study.Start (D.field "id" D.int) (D.field "x" D.float) (D.field "y" D.float)))
    , onDrag (D.map3 Study.Move (D.field "pointerId" D.int) (D.field "clientX" D.float) (D.field "clientY" D.float))
    , on "pointerup" (D.map Study.End (D.field "pointerId" D.int))
    , on "pointercancel" (D.map Study.End (D.field "pointerId" D.int))
    , preventDefaultOn "wheel" (D.map (\dy -> ( Study.Zoom (e ^ (-dy * 0.0015)), True )) (D.field "deltaY" D.float))
    ]
