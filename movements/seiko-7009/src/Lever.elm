module Lever exposing (Sample, advance, amplitude, atAngle, axis, balance, distance, escape, lift, pallet, pin, reference, rollerRadius, sample, strokeAt, studyTime, tip, tooth)

import Contact
import Geometry exposing (Path, Point, polar)
import Watch.Lever as Motion



-- All geometry is in the balance-to-escape frame, with the fork pivot at zero.


balance =
    ( -4.68, 3.1 )


escape =
    let
        ( x, y ) =
            polar (distance + Contact.spacing) axis
    in
    ( -4.68 + x, 3.1 + y )


axis =
    atan2 -0.66 3.77


distance =
    1.8473358880558157


amplitude =
    degrees 250


lift =
    degrees 53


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


pin =
    Motion.pin linkage


strokeAt =
    Motion.strokeAt linkage


advance =
    Contact.advance


reference =
    Contact.reference


tip : Float -> Float -> Point
tip side stroke =
    (Contact.contact side stroke).point


pallet : Float -> Path
pallet =
    Contact.pallet


tooth : Float -> Path
tooth =
    Contact.tooth
