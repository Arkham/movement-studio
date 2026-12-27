module Wheel exposing (center, cut, escape, face, fourth, third, windows)

import Cycloid
import Geometry exposing (..)



-- Estimated from the 7009A photographs, relative to pitch radius.


type alias Web =
    { arms : Int, hub : Float, rim : Float, halfWidth : Float }


center =
    Web 3 0.39 0.85 0.085


third =
    Web 3 0.325 0.855 0.088


fourth =
    Web 3 0.32 0.845 0.09



-- The escape blade is scaled in lever units, not by its pinion pitch.


escape =
    Web 4 0.3 0.97 0.067


windows : Web -> Float -> List Path
windows web scale =
    let
        half =
            pi / toFloat web.arms

        fillet =
            0.025

        -- Fillet centres lie one radius off the straight spoke flank.
        boundary radius offset steps =
            let
                angle =
                    half - asin ((web.halfWidth + fillet) / (radius + offset))

                ( x, y ) =
                    polar (radius + offset) angle

                corner =
                    arc fillet
                        (if offset > 0 then
                            angle + pi

                         else
                            angle
                        )
                        (half + pi / 2)
                        5
                        |> List.drop 1
                        |> List.map (\( u, v ) -> ( x + u, y + v ))
            in
            List.reverse (List.map (\( u, v ) -> ( u, -v )) corner)
                ++ arc radius -angle angle steps
                ++ corner

        opening =
            boundary web.rim -fillet 36 ++ List.reverse (boundary web.hub fillet 18)
    in
    repeat web.arms (\a _ -> List.map (\( u, v ) -> rotatePoint a ( scale * u, scale * v )) opening)


cut : Int -> Int -> Float -> Float -> Material -> List Path -> Node
cut n mate r h mat holes =
    let
        unit =
            2 * r / toFloat n
    in
    insetPlate h
        (0.038 * unit)
        mat
        (Cycloid.outline n mate r)
        holes


face : Float -> Float -> Material -> Material -> List Node
face radius z shadow light =
    let
        groove r w material =
            at 0 0 z [ insetPlate 0.003 (0.12 * w) material (circle r) [ circle (r - w) ] ]
    in
    [ groove (radius * 0.89) (radius * 0.007) shadow, groove (radius * 0.9) (radius * 0.004) light, groove (radius * 0.222) (radius * 0.009) light ]
