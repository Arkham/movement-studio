module BenchTest exposing (suite)

import Bench
import Expect
import Lever
import Profile
import Studio.Timing as Timing
import Test exposing (Test, describe, test)


advance steps state =
    List.foldl (\_ s -> Bench.update (Bench.Tick 100) s) state (List.range 1 steps)


suite : Test
suite =
    describe "Escapement timegrapher"
        [ test "recovers rate trim, amplitude and beat error from lift crossings" <|
            \_ ->
                let
                    settled =
                        Bench.initial
                            |> Bench.update Bench.Measure
                            |> Bench.update (Bench.AdjustRate 25 1.2)
                            |> advance 30
                in
                case Timing.measure Lever.lift Profile.reference.rate settled.history of
                    Just reading ->
                        Expect.all
                            [ \_ -> Expect.within (Expect.Absolute 0.2) 25 reading.rate
                            , \_ -> Expect.within (Expect.Absolute 1.0) settled.amplitude reading.amplitude
                            , \_ -> Expect.greaterThan 0.2 reading.error
                            ]
                            ()

                    Nothing ->
                        Expect.fail "Expected a timing reading after collecting crossings"
        , test "zero beat offset produces negligible beat error" <|
            \_ ->
                let
                    settled =
                        Bench.initial
                            |> Bench.update Bench.Measure
                            |> Bench.update (Bench.AdjustRate 0 0)
                            |> advance 30
                in
                case Timing.measure Lever.lift Profile.reference.rate settled.history of
                    Just reading ->
                        Expect.all
                            [ \_ -> Expect.within (Expect.Absolute 0.05) 0 reading.rate
                            , \_ -> Expect.within (Expect.Absolute 0.01) 0 reading.error
                            ]
                            ()

                    Nothing ->
                        Expect.fail "Expected a timing reading"
        ]
