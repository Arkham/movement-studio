module Studio.Timing exposing (Crossing, Reading, measure, panel, scope, signed)

import Html exposing (Html, button, div, span, text)
import Html.Attributes as A exposing (class)
import Html.Events exposing (onClick, onInput)
import Studio.Format exposing (fixed)
import Svg
import Svg.Attributes as S


type alias Crossing =
    { period : Float, pickup : Float, lift : Float }


type alias Reading =
    { rate : Float, amplitude : Float, error : Float, trace : List Float }



-- Use intervals between successive entries into lift, not frame times. A whole
-- number of tick/tock pairs cancels first-order asymmetry in the rate estimate.


measure : Float -> Int -> List { a | period : Float, pickup : Float, lift : Float } -> Maybe Reading
measure liftAngle frequency history =
    let
        ms =
            3600000 / toFloat frequency

        intervals =
            List.map2 (\later earlier -> earlier.period + later.pickup - earlier.pickup) history (List.drop 1 history)

        count =
            2 * (List.length intervals // 2)

        sampled =
            List.take count intervals

        n =
            toFloat count

        mean =
            List.sum sampled / n

        error =
            List.indexedMap
                (\i t ->
                    if modBy 2 i == 0 then
                        t

                    else
                        -t
                )
                sampled
                |> List.sum

        duration =
            List.take count history |> List.map .lift |> List.sum

        trace =
            List.foldl (\t points -> (Maybe.withDefault 0 (List.head points) + (1 - t) * ms) :: points) [ 0 ] (List.reverse sampled) |> List.reverse
    in
    if count < 4 then
        Nothing

    else
        Just
            { rate = 86400 * (1 / mean - 1)
            , amplitude = 90 * liftAngle / (pi * sin (pi * duration / (2 * n * mean)))
            , error = abs error * ms / n
            , trace = trace
            }


signed : Int -> Float -> String
signed digits x =
    (if x > 0 then
        "+"

     else
        ""
    )
        ++ fixed digits x


scope : { rate : Int, lift : Float, stalled : Bool, half : Int, history : List { a | period : Float, pickup : Float, lift : Float } } -> Html msg
scope cfg =
    let
        report =
            measure cfg.lift cfg.rate cfg.history

        stat name unit fmt =
            div [ class "reading" ] [ span [] [ text name ], Html.strong [] [ text (report |> Maybe.map fmt |> Maybe.withDefault "—") ], text unit ]

        trace =
            report |> Maybe.map .trace |> Maybe.withDefault []

        range =
            max 0.5 (List.map abs trace |> List.maximum |> Maybe.withDefault 0)

        point i delta =
            Svg.circle
                [ S.cx (String.fromInt (614 - (List.length trace - i - 1) * 9))
                , S.cy (String.fromFloat (29 - 25 * delta / range))
                , S.r "1.85"
                , S.fill
                    (if modBy 2 (cfg.half + i) == 0 then
                        "#f4c17a"

                     else
                        "#7edcd4"
                    )
                ]
                []
    in
    div [ class "timegraph" ]
        [ div [ class "readings" ]
            [ stat "Rate" "s/d" (\r -> signed 1 r.rate)
            , stat "Amplitude" "°" (\r -> fixed 0 r.amplitude)
            , stat "Beat error" "ms" (\r -> fixed 2 r.error)
            ]
        , div [ class "plot" ] [ Svg.svg [ S.class "timeplot", S.viewBox "0 0 628 58", S.preserveAspectRatio "none" ] (List.indexedMap point trace) ]
        , div [ class "scope-foot" ]
            [ text
                (if cfg.stalled then
                    "Stopped"

                 else if report == Nothing then
                    "Collecting lift crossings…"

                 else
                    "Timing residual · ±" ++ fixed 2 range ++ " ms"
                )
            , text (String.fromInt cfg.rate ++ " vph   /   " ++ String.fromInt (round (cfg.lift * 180 / pi)) ++ "° lift")
            ]
        ]


panel : { trim : Float, offset : Float, adjust : Float -> Float -> msg, extra : List (Html msg) } -> Html msg
panel cfg =
    let
        control label value units minimum maximum step change =
            div [ class "trim" ]
                [ div [ class "caption" ] [ text label, span [] [ text (signed 1 value ++ units) ] ]
                , Html.input [ A.type_ "range", A.min minimum, A.max maximum, A.step step, A.value (String.fromFloat value), A.attribute "aria-label" label, onInput (String.toFloat >> Maybe.withDefault value >> change) ] []
                ]
    in
    div [ class "rate-controls" ]
        ([ control "RATE TRIM" cfg.trim " s/d" "-90" "90" "1" (\x -> cfg.adjust x cfg.offset)
         , control "BEAT OFFSET" cfg.offset "°" "-2" "2" "0.05" (cfg.adjust cfg.trim)
         , button [ class "outline", onClick (cfg.adjust 0 0) ] [ text "Reset regulator" ]
         ]
            ++ cfg.extra
        )
