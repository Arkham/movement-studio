module Watch.Cycloid exposing (between, length, outline, tooth, trace)


type alias Point =
    ( Float, Float )


{-| The two flanks must use the SAME rolling circle. Its outside trace on
one pitch circle is conjugate to its inside trace on the other. Distances
in this module are in modules (pitch diameter / tooth count).
-}
trace : Float -> Float -> Float -> Point
trace radius roller s =
    let
        a =
            s / radius

        b =
            a + s / roller
    in
    ( (radius + roller) * cos a - roller * cos b
    , (radius + roller) * sin a - roller * sin b
    )


length ( x, y ) =
    sqrt (x * x + y * y)


between t ( ax, ay ) ( bx, by ) ( cx, cy ) =
    let
        blend a b c =
            (1 - t) ^ 2 * a + 2 * t * (1 - t) * b + t ^ 2 * c
    in
    ( blend ax bx cx, blend ay by cy )


tooth half =
    List.reverse (List.map (\( x, y ) -> ( x, -y )) (List.drop 1 half)) ++ half


outline teeth pitchRadius points =
    let
        unit =
            2 * pitchRadius / toFloat teeth

        section =
            points |> List.drop 1 |> List.map (\( x, y ) -> ( x * unit, y * unit ))

        rotate a ( x, y ) =
            ( x * cos a - y * sin a, x * sin a + y * cos a )
    in
    List.range 0 (teeth - 1) |> List.concatMap (\i -> List.map (rotate (2 * pi * toFloat i / toFloat teeth)) section)
