module Contact exposing (advance, axis, pallet, reference, spacing, stone, tooth)

import Watch.Club as Club
import Workshop exposing (escape, palletOffset, rotate)


axis =
    atan2 (Tuple.second offset) (Tuple.first offset)


offset =
    palletOffset escape


polar =
    Workshop.polar Workshop.origin


spacing =
    sqrt (Tuple.first offset * Tuple.first offset + Tuple.second offset * Tuple.second offset)


radius =
    3.142


geometry =
    Club.wheel { spacing = spacing, radius = radius, stoneLength = 1.15 }


stone =
    Club.stone geometry


advance =
    Club.advance geometry


reference =
    Club.reference


pallet =
    Club.pallet geometry



-- Preserve the straight impulse face between leading and heel.


tooth i =
    let
        p scale deg =
            polar (radius * scale) (degrees deg)
    in
    Workshop.mapPath (rotate (degrees (24 * i)))
        [ [ geometry.heel ]
        , [ p 0.985 -0.21 ]
        , [ p 0.945 -1.35, p 0.86 1.88, p 0.803 8.77 ]
        , [ p 0.796 17.5, p 0.796 21.6, p 0.82 23.6 ]
        , [ p 0.86 24.2 ]
        , [ p 0.973 19.2 ]
        ]
