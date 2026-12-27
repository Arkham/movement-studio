module DisassemblyTest exposing (suite)

import Assembly
import Bridges
import Cad.Solid exposing (Solid(..))
import Disassembly
import Expect
import Plate
import Shock
import Test exposing (Test, describe, test)
import Watch.Disassembly as Plan


suite : Test
suite =
    let
        number i part =
            { id = part.id, number = i + 1, name = part.name }

        steps =
            Bridges.forkBridge
                ++ Bridges.barrelBridge
                ++ Bridges.train
                ++ Bridges.escapeBridge
                |> List.indexedMap number
                |> Disassembly.plan
    in
    describe "Disassembly groups"
        [ test "every tray number belongs to exactly one removal" <|
            \_ ->
                let
                    components =
                        List.concatMap Tuple.second Assembly.sections |> List.indexedMap number

                    removals =
                        Disassembly.plan components
                in
                Expect.all
                    [ \_ -> Expect.equal 58 (List.length removals)
                    , \_ -> Expect.equal components (List.concatMap Plan.members removals)
                    , \_ -> Expect.equal 62 (List.length components)
                    ]
                    ()
        , test "the pierced ruby and metal setting lift together after the loose cap" <|
            \_ ->
                let
                    mounted p =
                        case p.solid of
                            Fuse [ Paint 0x00AA1856 _, Paint 0x00E8B85C _ ] ->
                                True

                            _ ->
                                False

                    setting items =
                        List.take 3 items |> List.map (\p -> ( p.id, mounted p ))
                in
                Expect.equal
                    [ [ ( "keeper", False ), ( "upperCap", False ), ( "upperHole", True ) ]
                    , [ ( "lowerSpring", False ), ( "lowerCap", False ), ( "lowerHole", True ) ]
                    ]
                    [ setting (Shock.upper [] Bridges.cock), setting (Shock.lower [] Plate.base) ]
        , test "only matching consecutive screws share a step" <|
            \_ ->
                steps
                    |> List.map (\s -> ( s.first.number, Disassembly.last s ))
                    |> Expect.equal [ ( 1, 2 ), ( 3, 3 ), ( 4, 5 ), ( 6, 6 ), ( 7, 9 ), ( 10, 10 ), ( 11, 11 ), ( 12, 12 ) ]
        , test "any of the three train screws selects the same removal" <|
            \_ ->
                List.map (\n -> Disassembly.at n steps) [ 7, 8, 9 ]
                    |> List.map (\step -> ( step.ordinal, step.name, List.map .number (Plan.members step) ))
                    |> Expect.equal (List.repeat 3 ( 5, "Train bridge screws", [ 7, 8, 9 ] ))
        , test "removal order does not depend on dense or ascending reference numbers" <|
            \_ ->
                let
                    parts =
                        [ { id = "trainBolt0", name = "Screw A", number = 18 }
                        , { id = "trainBolt1", name = "Screw B", number = 41 }
                        , { id = "bridge", name = "Bridge", number = 3 }
                        ]

                    order =
                        Disassembly.plan parts
                in
                Expect.equal
                    ( Just 1, Just [ 3 ], Nothing )
                    ( Plan.find 41 order |> Maybe.map .ordinal
                    , Plan.at 2 order |> Maybe.map (\s -> Plan.remaining s order |> List.map .number)
                    , Plan.find 19 order
                    )
        , test "unrelated parts with screw-like names stay separate" <|
            \_ ->
                [ { id = "spareBolt0", name = "Spare A", number = 1 }
                , { id = "spareBolt1", name = "Spare B", number = 2 }
                ]
                    |> Disassembly.plan
                    |> List.map .name
                    |> Expect.equal [ "Spare A", "Spare B" ]
        , test "a different screw family starts a new step even if adjacent" <|
            \_ ->
                List.take 2 Bridges.forkBridge
                    ++ List.take 2 Bridges.barrelBridge
                    |> List.indexedMap number
                    |> Disassembly.plan
                    |> List.map .name
                    |> Expect.equal [ "Pallet bridge screws", "Barrel bridge screws" ]
        ]
