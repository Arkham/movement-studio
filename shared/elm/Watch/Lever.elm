module Watch.Lever exposing (Linkage, Phase(..), Sample, atAngle, pin, rollerRadius, sample, strokeAt, studyPosition, studySeconds, studyTime)

{-| Swiss lever with a 15-tooth escape wheel. Each movement supplies its
own pivot spacing, lift angle and contact law.
-}


type alias Linkage =
    { distance : Float
    , lift : Float
    , reference : Float
    , advance : Float -> Float -> Float
    }


bank =
    degrees 5


rollerRadius linkage =
    linkage.distance * sin bank / sin (linkage.lift / 2 + bank)


pin linkage angle =
    let
        radius =
            rollerRadius linkage
    in
    ( radius * cos angle - linkage.distance, radius * sin angle )


type Phase
    = Free
    | Unlock
    | Impulse
    | Drop
    | Locked


type alias Sample =
    { balance : Float, fork : Float, release : Float, stroke : Float, phase : Phase, side : Float, escape : Float }


direction count =
    if modBy 2 count == 0 then
        -1

    else
        1


strokeAt : Linkage -> Float -> Float -> Float
strokeAt linkage side angle =
    let
        ( x, y ) =
            pin linkage (clamp (-linkage.lift / 2) (linkage.lift / 2) angle)
    in
    clamp 0 1 ((1 + side * atan2 -y -x / bank) / 2)


sample : Linkage -> Float -> Float -> Sample
sample linkage arc beats =
    let
        count =
            floor beats
    in
    atAngle linkage count (direction count * arc * cos (pi * (beats - toFloat count)))


atAngle : Linkage -> Int -> Float -> Sample
atAngle linkage count angle =
    let
        side =
            direction count

        stroke =
            strokeAt linkage side angle

        released =
            toFloat count + linkage.advance side stroke / 12

        phase =
            if stroke < 0.0000001 then
                Free

            else if stroke < 0.14 then
                Unlock

            else if stroke < 0.94 then
                Impulse

            else if stroke < 0.9999999 then
                Drop

            else
                Locked
    in
    { balance = angle
    , fork = side * bank * (2 * stroke - 1)
    , stroke = stroke
    , release = released
    , escape = linkage.reference - released * (2 * pi) / 30
    , phase = phase
    , side = side
    }


studySeconds =
    2.8



-- Allocate most of the study timeline to the narrow lift interval; only the
-- time parameter changes. Both modes use precisely the same linkage.


studyTime lift arc cycles =
    let
        n =
            toFloat (floor cycles)

        t =
            cycles - n

        start =
            acos (lift / (2 * arc)) / pi

        mapFree x =
            start * (x / 0.17)
    in
    n
        + (if t < 0.17 then
            mapFree t

           else if t > 0.83 then
            1 - mapFree (1 - t)

           else
            start + (t - 0.17) * (1 - 2 * start) / 0.66
          )


studyPosition lift arc beats =
    let
        n =
            toFloat (floor beats)

        f =
            beats - n

        edge =
            acos (lift / (2 * arc)) / pi
    in
    n
        + (if f < edge then
            f * 0.17 / edge

           else if f > 1 - edge then
            1 - (1 - f) * 0.17 / edge

           else
            0.17 + (f - edge) * 0.66 / (1 - 2 * edge)
          )
