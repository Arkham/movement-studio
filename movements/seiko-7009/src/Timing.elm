module Timing exposing (measure, panel, scope)

import Dynamics exposing (Peak, State)
import Html exposing (Html, div, text)
import Html.Attributes as A exposing (class)
import Lever
import Profile exposing (Profile)
import Studio.Format exposing (fixed)
import Studio.Timing as Scope exposing (Reading, signed)


measure : Int -> List Peak -> Maybe Reading
measure =
    Scope.measure Lever.lift


scope : Profile -> State -> Html msg
scope p physics =
    Scope.scope
        { rate = p.rate
        , lift = Lever.lift
        , stalled = physics.stalled
        , half = physics.half
        , history = physics.history
        }



-- A single serviced movement, not a factory acceptance range.


readings =
    [ ( "Dial up", ( 6, 242, 0 ) ), ( "Dial down", ( 2, 253, 0 ) ), ( "Crown right", ( -5, 220, 0 ) ), ( "Crown up", ( 4, 220, 0 ) ), ( "Crown left", ( 9, 219, 0.3 ) ), ( "Crown down", ( -4, 206, 0.3 ) ) ]


panel : State -> (Float -> Float -> msg) -> Html msg
panel physics adjust =
    let
        row ( name, ( rate, amp, err ) ) =
            Html.tr [] (List.map (\v -> Html.td [] [ text v ]) [ name, signed 0 rate, String.fromInt amp ++ "°", fixed 1 err ])
    in
    Scope.panel
        { trim = physics.trim
        , offset = physics.rest * 180 / pi
        , adjust = adjust
        , extra =
            [ div [ class "sample-data" ]
                [ div [ class "caption" ] [ text "REFERENCE · 7009A" ]
                , Html.table [] [ Html.thead [] [ Html.tr [] (List.map (\v -> Html.th [] [ text v ]) [ "Position", "s/d", "Arc", "ms" ]) ], Html.tbody [] (List.map row readings) ]
                , div [ class "desc" ] [ text "One serviced specimen, not tolerances. The trace measures the model independently. ", Html.a [ A.href "https://17jewels.info/movements/s/seiko/seiko-7009a/", A.target "_blank", A.rel "noopener" ] [ text "17jewels.info ↗" ] ]
                ]
            ]
        }
