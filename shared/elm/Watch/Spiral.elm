module Watch.Spiral exposing (Bend(..), Tangent(..), edges)


type Bend
    = Linear
    | Smooth


type Tangent
    = Forward
    | Centered


type alias Point =
    ( Float, Float )


{-| Sample an Archimedean spring, lifting the outer turn through the
curb pins to the stud. Offset both edges from the same neutral line.
-}
edges : { inner : Float, outer : Float, start : Float, studAngle : Float, stud : Float, regulator : Float, curb : Float, bend : Float, transition : Bend, tangent : Tangent, halfWidth : Float, steps : Int } -> { left : List Point, right : List Point }
edges spring =
    let
        sweep =
            spring.start - spring.studAngle

        toPin =
            spring.regulator - spring.studAngle

        pitch =
            spring.outer - spring.inner

        center i =
            let
                u =
                    toFloat i / toFloat spring.steps

                remaining =
                    (1 - u) * sweep

                a =
                    spring.studAngle + remaining

                spiral =
                    spring.inner + pitch * u

                terminal =
                    spring.stud - (spring.stud - spring.curb) * remaining / toPin

                t =
                    clamp 0 1 (1 - (remaining - toPin) / spring.bend)

                r =
                    case spring.transition of
                        Linear ->
                            if remaining < toPin then
                                terminal

                            else
                                spiral + (spring.curb - spring.outer + pitch * toPin / sweep) * t

                        Smooth ->
                            spiral + t * t * (3 - 2 * t) * (terminal - spiral)
            in
            ( r * cos a, r * sin a )

        points =
            List.map center (List.range 0 spring.steps)

        direction ( ax, ay ) ( bx, by ) =
            atan2 (by - ay) (bx - ax)

        tangents =
            case spring.tangent of
                Forward ->
                    let
                        angles =
                            List.map2 direction points (List.drop 1 points)
                    in
                    angles ++ List.drop (spring.steps - 1) angles

                Centered ->
                    List.map2 direction (center 0 :: List.take spring.steps points) (List.drop 1 points ++ [ center spring.steps ])

        side w =
            List.map2 (\( x, y ) a -> ( x + w * sin a, y - w * cos a )) points tangents
    in
    { left = side spring.halfWidth, right = side -spring.halfWidth }
