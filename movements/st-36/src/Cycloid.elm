module Cycloid exposing (Cut, Dimensions, cadOutline, dimensions, full)

import Watch.Cycloid as Wheel exposing (between, length, trace)
import Workshop exposing (Point, rotate)


type alias Path =
    List Point


type alias Cut =
    { teeth : Int, crest : Float }


{-| Tall watch teeth with radial sides and rounded cycloidal heads. The crest
is the height, in modules, at which rounding takes over from the working flank.
-}
full : Int -> Cut
full teeth =
    Cut teeth 0.95



-- Half the roller of a wheel is its mate's pitch radius, so each head runs
-- against a straight radial side. Pinion teeth are the thinner of the pair.


head : Cut -> Cut -> { half : Float, at : Float -> Point, roll : Float, tip : Float, roller : Float }
head own mate =
    let
        pitch =
            toFloat own.teeth / 2

        roller =
            toFloat mate.teeth / 4

        thickness =
            if own.teeth >= mate.teeth then
                1.56

            else
                1.4

        half =
            thickness / 2 / pitch

        at s =
            trace pitch roller s |> (\( x, y ) -> rotate half ( x, -y ))

        search n lo hi =
            let
                s =
                    (lo + hi) / 2

                p =
                    at s
            in
            if n == 0 then
                lo

            else if Tuple.second p > 0.26 && length p - pitch < own.crest then
                search (n - 1) s hi

            else
                search (n - 1) lo s

        roll =
            search 34 0 6

        shoulder =
            at roll
    in
    { half = half, at = at, roll = roll, tip = length shoulder + 0.62 * Tuple.second shoulder, roller = roller }


type alias Dimensions =
    { pitch : Float, roller : Float, tip : Float, root : Float, roll : Float }


dimensions : Cut -> Cut -> Dimensions
dimensions own mate =
    let
        pitch =
            toFloat own.teeth / 2

        ours =
            head own mate

        theirs =
            head mate own

        depth =
            max (theirs.tip - toFloat mate.teeth / 2 + 0.25) (2.75 - ours.tip + pitch)
    in
    { pitch = pitch, roller = ours.roller, tip = ours.tip, root = pitch - depth, roll = ours.roll }



-- A half-tooth runs from the crown to the middle of the next space.


profile : Cut -> Cut -> Path
profile own mate =
    let
        d =
            dimensions own mate

        flank =
            head own mate

        -- Coarse trains carry visible teeth; fine rims do not need the extra faces.
        ( cap, curve, fillet ) =
            if own.teeth <= 60 then
                ( 5, 6, 5 )

            else
                ( 3, 3, 3 )

        steps n f =
            List.map (\i -> f (toFloat i / toFloat n)) (List.range 1 n)

        shoulder =
            flank.at d.roll

        polar r a =
            Workshop.polar Workshop.origin r a

        foot =
            polar (d.root + 0.42) flank.half

        corner =
            polar (d.root + 0.02) (flank.half + 0.12 / d.pitch)
    in
    ( d.tip, 0 )
        :: steps cap (\t -> between t ( d.tip, 0 ) ( d.tip, 0.62 * Tuple.second shoulder ) shoulder)
        ++ steps curve (\t -> flank.at (d.roll * (1 - t)))
        ++ [ foot ]
        ++ steps fillet (\t -> between t foot corner (polar d.root (pi / toFloat own.teeth)))


{-| Each chord becomes a separate ruled face in the STEP export.
-}
cadOutline : Cut -> Cut -> Float -> Path
cadOutline own mate pitchRadius =
    Wheel.outline own.teeth pitchRadius (Wheel.tooth (profile own mate))
