module DisassemblyTest exposing (suite)

import Catalogue
import Dict
import Disassembly
import Expect
import Exploded
import Json.Decode as D
import Json.Encode as E
import Test exposing (Test, describe, test)
import Viewport
import Watch.Disassembly as Plan


suite : Test
suite =
    let
        steps =
            Disassembly.plan

        figure n =
            Plan.at n steps |> Maybe.map (.first >> .number)

        mode =
            Exploded.start Exploded.Stack

        frame step =
            let
                state =
                    Exploded.update (Exploded.Choose (Exploded.Sequence step)) Exploded.initial
            in
            E.object (Exploded.frame Viewport.initial state)
                |> D.decodeValue
                    (D.map3 (\split target layout -> ( split, target, List.sort (Dict.keys layout) ))
                        (D.field "split" D.bool)
                        (D.field "target" D.string)
                        (D.field "layout" (D.dict D.float))
                    )

        expected step =
            let
                numbers =
                    0 :: List.drop (step.ordinal - 1) Catalogue.numbers
            in
            Ok ( True, String.fromInt step.first.number, List.sort (List.map String.fromInt numbers) )
    in
    describe "Guided disassembly"
        [ test "55 steps retain the guide's gap before the winding stem" <|
            \_ ->
                List.map figure [ 0, 1, 53, 54, 55, 56 ]
                    |> Expect.equal [ Nothing, Just 1, Just 53, Just 55, Just 56, Nothing ]
        , test "each frame targets its own figure and retains only the plate and remaining layers" <|
            \_ ->
                List.map frame steps |> Expect.equal (List.map expected steps)
        , test "selecting an index or manual marker stays in the sequence" <|
            \_ ->
                List.map (Exploded.select mode >> Exploded.sequence >> Maybe.map .ordinal) [ 24, 25, 49, 50, 55, 56 ]
                    |> Expect.equal (List.map Just [ 24, 25, 49, 50, 54, 55 ])
        , test "every step resets to the same face-on camera as Dial or Back" <|
            \_ ->
                let
                    initial =
                        Viewport.initial

                    camera step =
                        let
                            exhibit =
                                Exploded.update (Exploded.Choose (Exploded.Sequence step)) Exploded.initial
                        in
                        (Viewport.reset True { initial | exhibit = exhibit }).aim

                    expectedCamera step =
                        (Viewport.side (Catalogue.page step.first.number == 2) initial).aim
                in
                List.map camera steps |> Expect.equal (List.map expectedCamera steps)
        , test "stack and tray picks open the same removal as the manual" <|
            \_ ->
                let
                    choices =
                        List.map (\source -> Exploded.select source 55) [ Exploded.Stack, Exploded.Tray, mode ]
                in
                List.map (Exploded.sequence >> Maybe.map .ordinal) choices
                    |> Expect.equal (List.repeat 3 (Just 54))
        , test "a missing marker never silently removes another layer" <|
            \_ ->
                Expect.equal ( Nothing, mode ) ( Disassembly.find 54, Exploded.select mode 54 )
        ]
