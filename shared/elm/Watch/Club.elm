module Watch.Club exposing (Stone, Wheel, advance, contact, pallet, reference, stone, wheel)

{-| Swiss club-tooth contact in the fork frame. Each pallet releases
half of a 15-tooth pitch. The two stone faces meet the same working corners.
-}


type alias Point =
    ( Float, Float )


type alias Wheel =
    { spacing : Float, leadingRadius : Float, leading : Point, heel : Point, entry : Stone, exit : Stone }


reference =
    degrees 216


polar r a =
    ( r * cos a, r * sin a )


rotatePoint a ( x, y ) =
    ( x * cos a - y * sin a, x * sin a + y * cos a )


add ( x, y ) ( a, b ) =
    ( x + a, y + b )


sub ( x, y ) ( a, b ) =
    ( x - a, y - b )


mul m ( x, y ) =
    ( m * x, m * y )


dot ( x, y ) ( a, b ) =
    x * a + y * b


norm p =
    sqrt (dot p p)


unit p =
    mul (1 / norm p) p


angle ( x, y ) =
    atan2 y x


fork side stroke =
    side * degrees 5 * (2 * stroke - 1)


start side =
    degrees (186 - 30 * side)


type alias Stone =
    { locking : Point, discharge : Point, axis : Point, width : Float, length : Float }


wheel : { spacing : Float, radius : Float, stoneLength : Float } -> Wheel
wheel { spacing, radius, stoneLength } =
    let
        leadingRadius =
            0.973 * radius

        leading =
            polar leadingRadius -(degrees 4.8)

        heel =
            ( radius, 0 )

        -- Establish lock, draw and end of impulse as three construction points.
        -- Motion between these points is solved from the two straight faces.
        construct side =
            let
                at u travel corner =
                    rotatePoint -(fork side u) (add ( spacing, 0 ) (rotatePoint (start side - degrees travel) corner))

                lock =
                    at 0.14 -0.22 leading

                discharge =
                    at 0.94 10 heel

                axis =
                    unit (sub (at 0 0 leading) lock)

                across =
                    sub discharge lock
            in
            Stone lock discharge axis (abs (dot (rotatePoint (pi / 2) axis) across)) stoneLength
    in
    Wheel spacing leadingRadius leading heel (construct -1) (construct 1)


stone { entry, exit } side =
    if side < 0 then
        entry

    else
        exit


pallet geometry side =
    let
        s =
            stone geometry side

        back =
            add s.locking (mul s.length s.axis)
    in
    [ s.discharge, s.locking, back, add back (mul s.width (rotatePoint (-pi / 2) s.axis)) ]



-- Intersect a flank with the circular path of the opposite working corner.
-- The two roots correspond to the approaching and departing intersections.


intersect sign r origin direction =
    let
        d =
            unit direction

        proj =
            dot d origin

        discriminant =
            r * r - dot origin origin + proj * proj
    in
    add origin (mul (sign * sqrt (max 0 discriminant) - proj) d)


engagement ({ spacing, leadingRadius, leading, heel } as geometry) side stroke =
    let
        s =
            stone geometry side

        f =
            fork side stroke

        center =
            polar spacing -f

        lock =
            sub s.locking center

        release =
            sub s.discharge center

        movingOnTooth =
            norm release >= leadingRadius

        ( rubyPoint, wheelPoint ) =
            if stroke < 0.14 then
                ( intersect 1 leadingRadius lock s.axis, leading )

            else if movingOnTooth then
                ( release, intersect 1 (norm release) leading (sub heel leading) )

            else
                ( intersect -1 leadingRadius lock (sub release lock), leading )

        delta =
            start side - f - angle rubyPoint + angle wheelPoint
    in
    { point = add center rubyPoint, travel = atan2 (sin delta) (cos delta) * 360 / (2 * pi), onClub = movingOnTooth }


contact geometry side stroke =
    engagement geometry side (min 0.94 stroke)


advance : Wheel -> Float -> Float -> Float
advance geometry side stroke =
    if stroke <= 0 then
        0

    else if stroke < 0.94 then
        (engagement geometry side stroke).travel

    else
        let
            t =
                clamp 0 1 ((stroke - 0.94) / 0.06)
        in
        10 + 0.9 * t + 1.1 * t * t
