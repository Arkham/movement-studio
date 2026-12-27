module BalanceTest exposing (suite)

import Balance
import Expect
import Mainspring
import Test exposing (Test, describe, test)


full =
    Mainspring.capacity


run seconds reserve state =
    Balance.advance seconds reserve state |> Tuple.first


near =
    Expect.within (Expect.Absolute 1.0e-8)



-- Largest movement of one part between frames a millisecond apart.


quickest field count reserve state =
    let
        frames =
            List.range 0 count |> List.map (\i -> Balance.sample (run (toFloat i / 1000) reserve state) |> field)
    in
    List.map2 (\p q -> abs (q - p)) frames (List.drop 1 frames) |> List.maximum |> Maybe.withDefault 9



-- Staggered starts, so the frames catch the wheel's drop at its fastest.


running field =
    List.range 0 9
        |> List.map (\i -> quickest field 400 full (run (toFloat i / 10000) full (Balance.initial full)))
        |> List.maximum
        |> Maybe.withDefault 0
        |> (*) 1.005


suite : Test
suite =
    describe "Balance at the end of the reserve"
        [ test "a diminishing swing still advances the escape wheel one half-tooth per beat" <|
            \_ ->
                let
                    start =
                        Balance.initial full

                    coast seconds =
                        Balance.sample (run seconds 0 start)

                    a =
                        coast (1 / 12)

                    b =
                        coast (3 / 12)

                    c =
                        coast (5 / 12)
                in
                Expect.all
                    [ \_ -> Expect.greaterThan 0 a.balance
                    , \_ -> Expect.lessThan 0 b.balance
                    , \_ -> Expect.greaterThan 0 c.balance
                    , \_ -> Expect.lessThan a.balance (abs b.balance)
                    , \_ -> Expect.lessThan (abs b.balance) c.balance
                    , \_ -> near (a.escape - degrees 24) c.escape
                    , \_ -> near (a.release + 1) b.release
                    , \_ -> near (b.release + 1) c.release
                    , \_ -> near a.fork c.fork
                    , \_ -> near -a.fork b.fork
                    ]
                    ()
        , test "the fork never jumps while the balance dies away, and settles midway" <|
            \_ ->
                let
                    frames =
                        List.range 0 6000 |> List.map (\i -> Balance.sample (run (toFloat i / 1000) 0 (Balance.initial full)))

                    swing from to =
                        frames |> List.drop from |> List.take (to - from) |> List.map (.fork >> abs) |> List.maximum |> Maybe.withDefault 9
                in
                Expect.all
                    [ \_ -> Expect.lessThan (running .fork) (quickest .fork 6000 0 (Balance.initial full))
                    , \_ -> Expect.lessThan (running .escape) (quickest .escape 6000 0 (Balance.initial full))
                    , \_ -> Expect.within (Expect.Absolute (degrees 0.001)) (degrees 5) (swing 500 800)
                    , \_ -> Expect.lessThan (degrees 4) (swing 4000 4200)
                    , \_ -> Expect.lessThan (swing 4000 4200) (swing 4500 4700)
                    , \_ -> near 0 (swing 5900 6000)
                    ]
                    ()
        , test "power restored from rest or mid-swing never makes the fork or wheel jump" <|
            \_ ->
                let
                    stops =
                        List.map (\t -> run t 0 (Balance.initial full)) [ 0.05, 0.2, 0.33, 0.7, 1.21, 1.6, 3.45, 3.6, 4, 6 ]

                    worst field =
                        List.map (quickest field 1500 full) stops |> List.maximum |> Maybe.withDefault 9
                in
                Expect.all
                    [ \_ -> Expect.lessThan (running .fork) (worst .fork)
                    , \_ -> Expect.lessThan (running .escape) (worst .escape)
                    , \_ -> Expect.equal True (List.all (\s -> not (run 1.5 full s).held) stops)
                    ]
                    ()
        , test "the train runs on for seconds without power, then stays locked as the balance settles" <|
            \_ ->
                let
                    start =
                        Balance.initial full

                    ( runningDown, reserve ) =
                        Balance.advance 2 0 start

                    locked =
                        run 4 0 start

                    split =
                        List.foldl (\_ -> run (1 / 60) 0) start (List.range 1 240)

                    stopped =
                        run 6 0 start
                in
                Expect.all
                    [ \_ -> near 0 reserve
                    , \_ -> near 12.5 runningDown.beats
                    , \_ -> Expect.greaterThan (Balance.sample runningDown).release (Balance.sample locked).release
                    , \_ -> Expect.equal True locked.held
                    , \_ -> Expect.greaterThan 0 locked.arc
                    , \_ -> near locked.beats split.beats
                    , \_ -> near (Balance.sample locked).balance (Balance.sample split).balance
                    , \_ -> near (Balance.sample locked).release (Balance.sample stopped).release
                    , \_ -> Expect.equal False (Balance.moving 0 stopped)
                    ]
                    ()
        , test "a frame crossing depletion only spends the available reserve" <|
            \_ ->
                let
                    start =
                        Balance.initial 0.05

                    ( coast, remaining ) =
                        Balance.advance 0.15 0.05 start

                    stopped =
                        run 4 remaining coast
                in
                Expect.all
                    [ \_ -> near 0 remaining
                    , \_ -> near 1 (Balance.sample coast).release
                    , \_ -> Expect.equal True (Balance.moving remaining coast)
                    , \_ -> Expect.equal False (Balance.moving remaining stopped)
                    , \_ -> near 0 (Balance.sample stopped).balance
                    , \_ -> near (Balance.sample coast).release (Balance.sample stopped).release
                    , \_ -> near (Balance.sample coast).escape (Balance.sample stopped).escape
                    ]
                    ()
        , test "a winding too weak to unlock stays stopped without consuming the reserve" <|
            \_ ->
                let
                    stopped =
                        Balance.initial 0

                    ( weak, remaining ) =
                        Balance.advance 20 1 stopped

                    winding =
                        run 0.05 full stopped

                    settling =
                        run 3 1 winding
                in
                Expect.all
                    [ \_ -> near 1 remaining
                    , \_ -> Expect.equal stopped weak
                    , \_ -> Expect.equal False (Balance.moving remaining weak)
                    , \_ -> Expect.equal False (Balance.moving remaining settling)
                    , \_ -> Expect.equal False (run 1 full weak).held
                    ]
                    ()
        , test "rewinding builds amplitude from rest and reaches the torque-dependent swing" <|
            \_ ->
                let
                    stopped =
                        run 6 0 (Balance.initial full)

                    first =
                        run 0.1 full stopped

                    later =
                        run 0.7 full stopped

                    settled =
                        run 5 full stopped
                in
                Expect.all
                    [ \_ -> Expect.equal True (Balance.moving full stopped)
                    , \_ -> near 0 (run 0 full stopped).arc
                    , \_ -> Expect.greaterThan 0 first.arc
                    , \_ -> Expect.lessThan later.arc first.arc
                    , \_ -> Expect.lessThan settled.arc later.arc
                    , \_ -> Expect.within (Expect.Absolute (degrees 0.2)) (Balance.target full) settled.arc
                    ]
                    ()
        , test "rewinding during coast preserves phase, and the decay is independent of frame rate" <|
            \_ ->
                let
                    start =
                        Balance.initial full

                    coast =
                        run 0.4 0 start

                    split =
                        List.foldl (\_ -> run (1 / 60) 0) start (List.range 1 24)

                    rewind =
                        run 0 full coast
                in
                Expect.all
                    [ \_ -> near (Balance.sample coast).balance (Balance.sample rewind).balance
                    , \_ -> near (Balance.sample coast).balance (Balance.sample split).balance
                    , \_ -> Expect.greaterThan coast.arc (run 0.1 full coast).arc
                    ]
                    ()
        ]
