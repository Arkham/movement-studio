module LayersTest exposing (suite)

import Expect
import Studio.Exploded as Exhibit
import Studio.Layers as Layers
import Studio.Navigation as Navigation
import Test exposing (Test, describe, test)


suite : Test
suite =
    let
        back =
            [ "Winding", "Bridges", "Barrel", "Mainplate" ]

        peeled =
            Layers.initial
                |> Layers.select back "Bridges"
                |> Layers.toggle "Barrel"

        facing angle previous =
            Navigation.dialSide previous { x = 0, y = degrees angle }

        jitter =
            [ 88, 92, 89, 91, 88 ]
    in
    describe "Assembly turns"
        [ test "jitter around edge-on keeps the last unambiguous side" <|
            \_ ->
                Expect.equal ( False, True ) ( List.foldl facing False jitter, List.foldl facing True jitter )
        , test "turning in either direction crosses once the other face is visible" <|
            \_ ->
                Expect.equal ( True, False, True )
                    ( facing 100 False, facing 80 True, Navigation.dialSide False { x = pi, y = 0 } )
        , test "manual visibility and the selected layer survive a round trip" <|
            \_ ->
                peeled
                    |> Layers.navigate Navigation.Back Navigation.Dial
                    |> Layers.navigate Navigation.Dial Navigation.Back
                    |> Expect.equal { selection = "Bridges", hidden = [ "Barrel" ], peeled = [ "Winding" ] }
        , test "revealing a peeled layer leaves the explicit hide alone" <|
            \_ ->
                Layers.toggle "Winding" peeled
                    |> Expect.equal { selection = "Bridges", hidden = [ "Barrel" ], peeled = [] }
        , test "isolation spans both faces until reset" <|
            \_ ->
                let
                    layers =
                        "Dial" :: back

                    isolated =
                        Layers.isolate layers peeled |> Layers.navigate Navigation.Back Navigation.Dial
                in
                Expect.all
                    [ \_ -> Expect.equal True (Layers.isolated layers isolated)
                    , \_ -> Expect.equal True (Layers.isHidden "Dial" isolated)
                    , \_ -> Expect.equal Layers.initial (Layers.select [ "Dial" ] Layers.all isolated)
                    ]
                    ()
        , test "switching studies starts a fresh assembly" <|
            \_ -> Expect.equal Layers.initial (Layers.navigate (Navigation.Exploded Exhibit.Stack) Navigation.Back peeled)
        ]
