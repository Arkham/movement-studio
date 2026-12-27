module Contact exposing (advance, contact, leading, pallet, reference, spacing, stone, tooth)

import Geometry exposing (Path, curve, polar, rotatePoint)
import Watch.Club as Club


spacing =
    1.65


radius =
    1.47


geometry =
    Club.wheel { spacing = spacing, radius = radius, stoneLength = 0.55 }


stone =
    Club.stone geometry


advance =
    Club.advance geometry


reference =
    Club.reference


pallet =
    Club.pallet geometry


contact =
    Club.contact geometry


leading =
    geometry.leading



-- Proportions digitized from the supplied macro. The straight impulse table
-- must not be rounded into the undercut or the following tooth's heel.


tooth : Float -> Path
tooth a =
    let
        p scale deg =
            polar (radius * scale) (degrees deg)

        nose =
            p 0.826 -0.9

        root =
            p 0.754 -5.7

        neck =
            p 0.945 -25.35
    in
    List.reverse <|
        List.map (rotatePoint a)
            ([ geometry.heel, leading ]
                ++ curve nose (p 0.778 0.11) (p 0.751 -1.76) root
                ++ List.drop 1 (curve root (p 0.759 -15.23) (p 0.841 -22.12) neck)
                ++ [ p 0.985 -24.21 ]
            )
