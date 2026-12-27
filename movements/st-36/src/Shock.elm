module Shock exposing (lower, upper)

import Cad.Solid exposing (Solid(..))
import Workshop exposing (..)



-- The heel is a hinge. Two ears at its end stay trapped under the cheeks of the
-- slot, so the unhooked spring swings open without coming free. ST36 41:02-41:25.


lyre upperSeat =
    let
        heel =
            if upperSeat then
                -1.3

            else
                -1.12

        tip =
            if upperSeat then
                1.27

            else
                1.14

        half =
            [ [ ( heel, 0.335 ) ]
            , [ ( heel + 0.15, 0.335 ) ]
            , [ ( heel + 0.15, 0.245 ) ]
            , [ ( -0.81, 0.245 ), ( -0.76, 0.245 ) ]
            , [ ( -0.735, 0.3 ), ( -0.69, 0.44 ), ( -0.541, 0.631 ) ]
            , [ ( -0.364, 0.708 ), ( -0.104, 0.451 ), ( 0.113, 0.451 ) ]
            , [ ( 0.369, 0.711 ), ( 0.577, 0.602 ), ( 0.68, 0.472 ) ]
            , [ ( 0.747, 0.34 ), ( 0.759, 0.316 ) ]
            , [ ( 0.806, 0.316 ) ]
            , [ ( tip - 0.042, 0.316 ), ( tip, 0.316 ) ]
            , [ ( tip, 0.274 ) ]
            , [ ( tip, 0.21 ), ( tip, 0.174 ) ]
            , [ ( tip - 0.036, 0.174 ) ]
            , [ ( 0.703, 0.174 ), ( 0.668, 0.174 ) ]
            , [ ( 0.65, 0.216 ), ( 0.603, 0.34 ), ( 0.513, 0.461 ) ]
            , [ ( 0.388, 0.527 ), ( 0.174, 0.318 ), ( -0.179, 0.318 ) ]
            , [ ( -0.388, 0.527 ), ( -0.549, 0.438 ), ( -0.65, 0.197 ) ]
            ]

        mirror ( x, y ) =
            ( x, -y )

        reverseEdge segment next =
            List.map mirror (next :: List.reverse (List.drop 1 segment))

        opposite =
            List.map2 reverseEdge half (List.filterMap List.head (List.drop 1 half) ++ [ ( -0.65, 0 ) ]) |> List.reverse
    in
    profile springSeat 0.055 0 (half ++ opposite ++ [ [ ( heel, -0.335 ) ] ]) [] []


housing upperSeat r =
    let
        -- The upper shoulder locates both split collars above the cock.
        shoulder =
            if upperSeat then
                [ ( r, 0.53 ), ( 2.045, 0.53 ), ( 2.087, 0.555 ), ( 2.087, 0.69 ), ( 2.051, 0.726 ), ( 1.965, 0.726 ), ( 1.916, 0.645 ), ( 1.827, 0.645 ), ( 1.708, 0.765 ), ( 1.642, 0.8 ) ]

            else
                [ ( r, 0.725 ), ( r - 0.067, 0.787 ), ( r - 0.116, 0.787 ), ( r - 0.162, 0.728 ) ]

        cup =
            Revolve
                { x = 0
                , y = 0
                , z = 0
                , profile =
                    [ ( 0.29, 0 ), ( r - 0.07, 0 ), ( r, 0.07 ) ]
                        ++ shoulder
                        ++ [ ( 1.029, 0.8 ), ( 0.94, 0.8 ), ( 0.874, 0.74 ), ( 0.845, 0.68 ), ( 0.81, 0.31 ), ( 0.57, 0.07 ), ( 0.29, 0.07 ) ]
                }

        -- The heel pivots under a crossbar; the split tips tuck sideways under the cheeks.
        channel start end floor =
            AlongX 0
                (plate start
                    (end - start)
                    [ ( -floor, -0.268 ), ( -floor, 0.268 ), ( -0.758, 0.268 ), ( -0.805, 0.374 ), ( -0.86, 0.374 ), ( -0.86, -0.374 ), ( -0.805, -0.374 ), ( -0.758, -0.268 ) ]
                    []
                )

        heel =
            if upperSeat then
                [ channel -1.34 0 0.452
                , channel -1.8 -1.3 0.6
                , plate 0.537 0.208 (box ( -1.225, 0 ) 0.23 0.71) []
                ]

            else
                [ channel -1.06 0 0.548
                , plate 0.574 0.17 (box ( -1.045, 0 ) 0.22 0.7) []
                ]

        tips =
            if upperSeat then
                [ channel 0 1.849 0.566
                , plate 0.625 0.12 (box ( 1.016, 0 ) 0.653 0.729) []
                ]

            else
                [ channel 0 1.102 0.574
                , plate 0.62 0.122 (box ( 0.914, 0 ) 0.535 0.69) []
                ]
    in
    Cut cup (heel ++ tips)



-- The oil faces stay at the staff endshake datums. The 6497 dimensions
-- are estimates of the distance from each face to the spring contact.


springSeat =
    0.68


seatDepth upperSeat =
    if upperSeat then
        0.31

    else
        0.18


ledge upperSeat =
    springSeat - seatDepth upperSeat


jewelRadius =
    0.47


jewelFoot =
    0.31


bevelHeight =
    0.094


jewelBase upperSeat =
    ledge upperSeat - 0.29



-- The metal bore grips the cylindrical band and follows the foot bevel.


chaton upperSeat =
    Revolve
        { x = 0
        , y = 0
        , z = 0
        , profile =
            [ ( jewelFoot, 0.08 )
            , ( 0.36, 0.08 )
            , ( 0.385, 0.105 )
            , ( 0.56, 0.105 )
            , ( 0.6, 0.13 )
            , ( 0.735, 0.28 )
            , ( 0.775, 0.3 )
            , ( 0.775, 0.595 )
            , ( 0.74, 0.63 )
            , ( 0.705, 0.63 )
            , ( 0.695, 0.62 )
            , ( 0.695, ledge upperSeat )
            , ( jewelRadius, ledge upperSeat )
            , ( jewelRadius, jewelBase upperSeat + bevelHeight )
            , ( jewelFoot, jewelBase upperSeat )
            ]
        }



-- A domed balance jewel in the proportions of the Seitz manual's section. The
-- dome faces the cap across the oil gap; the cup faces the balance.


pierced upperSeat =
    let
        ( r, bore, height ) =
            ( jewelRadius, 0.07, 0.28 )

        band =
            0.185

        rise =
            height - band

        sphere =
            (r * r + rise * rise) / (2 * rise)

        mouth =
            bore + 0.008

        dome i =
            let
                x =
                    r + (mouth - r) * i / 10
            in
            ( x, height - sphere + sqrt (sphere * sphere - x * x) )

        land =
            0.185

        end =
            acos (mouth / 0.26)

        cup i =
            let
                a =
                    end * (1 - i / 8)
            in
            ( 0.26 * cos a, land * sin a / sin end )
    in
    Revolve
        { x = 0
        , y = 0
        , z = jewelBase upperSeat
        , profile =
            [ ( jewelFoot, 0 ), ( r, bevelHeight ) ]
                ++ List.map (toFloat >> dome) (List.range 0 10)
                ++ [ ( bore, land + 0.045 ) ]
                ++ List.map (toFloat >> cup) (List.range 0 8)
        }


cap upperSeat =
    let
        radius =
            0.675

        -- Estimated from Incabloc's CPB section, not a Sea-Gull dimension.
        rise =
            0.1

        sphere =
            (radius * radius + rise * rise) / (2 * rise)

        -- Keep a station at the closest point of the lyre's inner curve.
        contact =
            0.37025

        arc r =
            sqrt (sphere * sphere - r * r)

        crown r =
            ( r, seatDepth upperSeat + (arc r - arc contact) )

        span start end =
            List.map (\i -> crown (start + (end - start) * toFloat i / 10)) (List.range 1 10)
    in
    Revolve
        { x = 0
        , y = 0
        , z = ledge upperSeat
        , profile =
            [ ( 0, 0 ), ( 0.625, 0 ), ( radius, 0.03 ), crown radius ]
                ++ span radius contact
                ++ span contact 0
        }


setting id spring label r transform beforeSupport support =
    let
        upperSeat =
            r > 1.5
    in
    [ part spring (label ++ " lyre spring") (transform (lyre upperSeat))
    , part (id ++ "Cap") (label ++ " cap jewel") (transform (cap upperSeat))
    , part (id ++ "Hole")
        (label ++ " pierced jewel")
        (Fuse [ ruby (transform (pierced upperSeat)), gold (transform (chaton upperSeat)) ])
    ]
        ++ beforeSupport
        ++ [ { support | solid = Fuse [ support.solid, Paint 0x00D7DBE0 (transform (housing upperSeat r)) ] } ]


upper =
    setting "upper" "keeper" "Upper" 1.81 (place balance (4.02 + deckLevel) (degrees -39))



-- Closed end toward the rim, split tips toward the centre, as at 33:10.


lower =
    setting "lower" "lowerSpring" "Lower" 1.26 (\s -> place balance (0.8 + dialSeat) (degrees -96) (AlongX 0 (AlongX 0 s)))
