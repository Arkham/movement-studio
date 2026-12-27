module AssemblyTest exposing (suite)

import CadScene
import Catalogue
import Expect
import Exploded
import Json.Decode as D
import Json.Encode as E
import Movement
import Studio.Meshing as Meshing
import Test exposing (..)
import Viewport


near a b =
    abs (a - b) < 0.00001


suite =
    describe "Scene assembly"
        [ test "reference views request each modeled service step exactly once" <|
            \_ ->
                CadScene.layers
                    |> List.concatMap (\( _, _, items ) -> List.filterMap (D.decodeValue (D.field "cadStep" D.int) >> Result.toMaybe) items)
                    |> Expect.equal (List.filter (\n -> not (List.member n [ 1, 54 ])) (List.range 0 56))
        , test "guide metadata and both page sets cover the numbered parts" <|
            \_ ->
                List.map .number Catalogue.entries |> Expect.equal (List.filter ((/=) 54) (List.range 1 56))
        , test "the winding stem retains its original figure and part numbers" <| \_ -> Expect.equal (Just "354 022") (Catalogue.partNumber (Catalogue.get 55))
        , test "full stack keeps fine control and doubles the maximum layer spacing" <|
            \_ ->
                let
                    v =
                        Viewport.initial

                    spacing i =
                        let
                            frame =
                                Exploded.frame { v | spread = toFloat i / 100 } Exploded.initial
                        in
                        D.decodeValue (D.field "spacing" D.float) (E.object frame) |> Result.withDefault -1

                    samples =
                        List.map spacing (List.range 0 100)
                in
                Expect.equal True
                    (near (spacing 0) 0
                        && near (spacing 60) 0.6
                        && near (spacing 100) 2
                        && List.all identity (List.map2 (<) samples (List.drop 1 samples))
                    )
        , test "tray cells follow the numbered scene layers, including the hands and the gap at 54" <|
            \_ ->
                let
                    state =
                        Exploded.update (Exploded.Choose Exploded.Tray) Exploded.initial

                    tray =
                        Exploded.frame Viewport.initial state
                            |> E.object
                            |> D.decodeValue (D.field "tray" (D.list (D.field "key" D.string)))
                in
                CadScene.layers
                    |> List.filterMap
                        (\( n, _, _ ) ->
                            if n == 0 then
                                Nothing

                            else
                                Just (String.fromInt n)
                        )
                    |> Ok
                    |> Expect.equal tray
        , test "a pinch resumes the orbit from the surviving finger without selecting a layer" <|
            \_ ->
                let
                    contact id x =
                        { id = id, pos = Viewport.XY x 10 }

                    down id x =
                        Viewport.Down { contact = contact id x, layer = "dial", names = [], shift = False, button = 0, left = 0, top = 0 }

                    send action v =
                        Viewport.update 0 action False "all" v

                    moved =
                        List.foldl (\action v -> Tuple.first (send action v))
                            Viewport.initial
                            [ down 1 10, down 2 30, Viewport.Move (contact 2 50), Viewport.Up (contact 1 10), Viewport.Move (contact 2 55) ]

                    ( end, pick ) =
                        send (Viewport.Up (contact 2 55)) moved
                in
                Expect.all
                    [ \_ -> Expect.within (Expect.Absolute 0.00001) 2 end.zoom
                    , \_ -> Expect.within (Expect.Absolute 0.00001) (pi + 0.04) end.y
                    , \_ -> Expect.equal Nothing pick
                    ]
                    ()
        , test "pinching gears holds the phase and a remaining finger can continue turning them" <|
            \_ ->
                let
                    initial =
                        Meshing.initial identity (Meshing.Study "Pair" "A" "B" () 10 20)

                    moved =
                        List.foldl (Meshing.update identity)
                            initial
                            [ Meshing.Start 1 10 0, Meshing.Start 2 30 0, Meshing.Move 2 50 0, Meshing.Tick 1, Meshing.End 1, Meshing.Move 2 66 0 ]
                in
                Expect.all
                    [ \_ -> Expect.within (Expect.Absolute 0.00001) 2 moved.zoom
                    , \_ -> Expect.within (Expect.Absolute 0.00001) 0.1 moved.cycles
                    ]
                    ()
        , test "the lamp eases to the pointer and stays put without further motion" <|
            \_ ->
                let
                    aim x state =
                        Viewport.update 0 (Viewport.Light x 400) False "all" state |> Tuple.first

                    tick =
                        Viewport.advance 0.016 False

                    start =
                        Viewport.initial |> aim 900

                    first =
                        tick start

                    settled =
                        List.foldl (\_ -> tick) first (List.range 1 64)

                    returning =
                        settled |> aim 100 |> tick
                in
                Expect.all
                    [ \_ -> Expect.equal True (first.spot.x > 0 && first.spot.x < 0.8)
                    , \_ -> Expect.equal settled.lightTarget (tick settled).spot
                    , \_ -> Expect.equal True (returning.spot.x > 0 && returning.spot.x < settled.spot.x)
                    ]
                    ()
        , test "a running or paused flip converges instead of alternating at the half-turn" <|
            \_ ->
                let
                    settle elapsed v =
                        Viewport.advance elapsed False v

                    start =
                        Viewport.reset False Viewport.initial

                    end =
                        List.foldl settle start (List.repeat 15 [ 0.013, 0.025, 0.01, 0.021, 0.016 ] |> List.concat)
                in
                Expect.equal True (near end.x 0 && near end.y 0 && end.aim == Nothing)
        ]
