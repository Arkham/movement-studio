module Lever exposing (Sample, amplitude, atAngle, axis, held, lift, rollerRadius, sample, study, studyPoses, studyTime)

import Contact
import Watch.Lever as Motion
import Workshop


axis =
    atan2 (Tuple.second offset) (Tuple.first offset)


offset =
    Workshop.palletOffset Workshop.balance


distance =
    sqrt (Tuple.first offset ^ 2 + Tuple.second offset ^ 2)


amplitude =
    degrees 285


lift =
    degrees 44


linkage =
    { distance = distance, lift = lift, reference = Contact.reference, advance = Contact.advance }


type alias Sample =
    Motion.Sample


rollerRadius =
    Motion.rollerRadius linkage


sample =
    Motion.sample linkage


atAngle =
    Motion.atAngle linkage


studyTime =
    Motion.studyTime lift



-- After the last release the fork can still rock the locked wheel by the draw.


held : Int -> Float -> Sample
held count angle =
    let
        free =
            atAngle count angle

        recoil =
            Contact.advance free.side (min 0.14 free.stroke)
    in
    { free | release = toFloat count, escape = Contact.reference - (toFloat count + recoil / 12) * (2 * pi) / 30 }



-- Two beats in evenly weighted steps, as previewed and as checked for collisions.


studyPoses =
    48


study : Int -> Sample
study i =
    2 * toFloat i / studyPoses |> studyTime amplitude |> sample amplitude
