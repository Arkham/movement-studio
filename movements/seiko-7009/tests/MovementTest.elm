module MovementTest exposing (suite)

import CadScene
import Crown
import Dynamics
import Expect
import Fuzz
import Geometry exposing (tau)
import Json.Decode as D
import Lever
import Movement
import Profile
import Test exposing (..)
import Time
import Train
import Watch.Timebase as Timebase
import Winding


close =
    Expect.within (Expect.Absolute 0.000001)


suite =
    describe "Movement study"
        [ test "gear axes do not advance between releases" <| \_ -> Expect.equal (Train.angles 21600 199) (Train.angles 21600 199.44)
        , test "one beat releases half an escape-wheel tooth" <| \_ -> close (-tau / 30) ((Train.angles 21600 1).escape - (Train.angles 21600 0).escape)
        , test "one hour advances center once, third 6.4 times, fourth sixty times" <|
            \_ ->
                let
                    a =
                        Train.angles 21600 0

                    b =
                        Train.angles 21600 21600
                in
                Expect.all [ \_ -> close tau (b.center - a.center), \_ -> close (-6.4 * tau) (b.third - a.third), \_ -> close (60 * tau) (b.fourth - a.fourth), \_ -> close (-720 * tau) (b.escape - a.escape) ] ()
        , fuzz (Fuzz.intRange 1 10000) "the fourth wheel stays synchronized across a change of beat rate" <|
            \seconds ->
                let
                    angle rate bps =
                        (Train.angles rate (toFloat (seconds * bps))).fourth
                in
                close (angle 21600 6) (angle 28800 8)
        , test "the CAD and hand timebases agree at different beat rates" <|
            \_ ->
                let
                    angle rate beats =
                        CadScene.motion rate (Lever.sample Lever.amplitude beats) Winding.initial Crown.initial
                            |> D.decodeValue (D.at [ "motions", "fourth-wheel", "radians" ] D.float)
                            |> Result.withDefault 999
                in
                Expect.all
                    [ \_ -> close (tau / 60) (abs (angle 18000 5))
                    , \_ -> close (angle 18000 5) (angle 21600 6)
                    , \_ -> close (angle 21600 6) (angle 28800 8)
                    ]
                    ()
        , test "a 19,800 vph balance stays on the beat grid across odd seconds" <|
            \_ ->
                let
                    at ms =
                        Timebase.localSeconds 19800 Time.utc (Time.millisToPosix ms)
                in
                Expect.all
                    [ \_ -> close 2.75 (Timebase.hertz 19800)
                    , \_ -> close (10 / 11) (at 1000)
                    , \_ -> close (12 / 11) (at 1091)
                    , \_ -> close 2 (at 2000)
                    ]
                    ()
        , test "motion works turn the hour wheel once per twelve turns of the cannon pinion" <|
            \_ ->
                let
                    start =
                        Train.motion 0

                    end =
                        Train.motion 43200
                in
                Expect.all [ \_ -> close (12 * tau) (end.cannon - start.cannon), \_ -> close tau (end.hour - start.hour) ] ()
        , test "the Seiko study's fourth wheel drives a 12:1 escape pinion" <|
            \_ ->
                let
                    f =
                        Train.fourth 21600
                in
                Expect.equal ( 84, 7 ) ( f.wheel, f.pinion )
        , test "setting time in crown position 2 moves hour & minute hands without moving seconds or fourth wheel" <|
            \_ ->
                let
                    angleOf key node =
                        D.decodeValue (D.at [ "angles", key ] D.float) node
                            |> Result.withDefault 999

                    cadAngleOf key node =
                        D.decodeValue (D.at [ "cad", "motions", key, "radians" ] D.float) node
                            |> Result.withDefault 999

                    baseCrown =
                        Crown.initial |> Crown.update 0 (Crown.Pull Crown.Time)

                    turnedCrown =
                        Crown.update 0 (Crown.Turn 30) baseCrown

                    before =
                        Movement.pose Profile.reference Dynamics.initial Winding.initial baseCrown

                    after =
                        Movement.pose Profile.reference Dynamics.initial Winding.initial turnedCrown
                in
                Expect.all
                    [ \_ -> Expect.greaterThan 0.01 (abs (angleOf "minutes" before - angleOf "minutes" after))
                    , \_ -> Expect.greaterThan 0.001 (abs (angleOf "hours" before - angleOf "hours" after))
                    , \_ -> close (angleOf "seconds" before) (angleOf "seconds" after)
                    , \_ -> close (cadAngleOf "fourth-wheel" before) (cadAngleOf "fourth-wheel" after)
                    ]
                    ()
        ]
