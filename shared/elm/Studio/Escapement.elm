module Studio.Escapement exposing (nextPhase, panel, phaseName, phases, scrubber)

import Html exposing (Html, aside, button, div, input, span, strong, text)
import Html.Attributes as A exposing (attribute, class, classList, title)
import Html.Events exposing (onClick, onInput)
import Studio.Format as Format
import Studio.Ui exposing (pressed)
import Watch.Lever exposing (Phase(..), Sample)


phaseTimes =
    [ ( Free, "Free arc", 0.09 ), ( Unlock, "Unlock", 0.215 ), ( Impulse, "Impulse", 0.52 ), ( Drop, "Drop", 0.811 ), ( Locked, "Lock", 0.91 ) ]


phaseName phase =
    phaseTimes |> List.filter (\( key, _, _ ) -> key == phase) |> List.head |> Maybe.map (\( _, label, _ ) -> label) |> Maybe.withDefault ""


nextPhase position =
    let
        fraction =
            position - toFloat (floor position)
    in
    phaseTimes |> List.map (\( _, _, v ) -> v) |> List.filter (\v -> v > fraction + 0.0001) |> List.head |> Maybe.withDefault 1.09


phases : Phase -> (Float -> msg) -> Html msg
phases current jump =
    let
        phase ( key, name, t ) =
            button
                [ classList [ ( "phase-step", True ), ( "chosen", current == key ) ]
                , pressed (current == key)
                , onClick (jump t)
                , title ("Pause at " ++ name)
                ]
                [ span [] [], text name ]
    in
    div [ class "phases" ] (List.map phase phaseTimes)


type alias Panel msg =
    { labels : Bool
    , toggleLabels : msg
    , lenses : List ( String, Bool, msg )
    , timing : List ( String, Bool, msg )
    , sample : Sample
    , advance : Float
    , amplitude : Float
    , limits : ( Int, Int )
    , adjust : Float -> msg
    }


panel : Panel msg -> List (Html msg) -> Html msg
panel config body =
    let
        choice css ( name, chosen, msg ) =
            button [ classList [ ( css, True ), ( "chosen", chosen ) ], pressed chosen, onClick msg ] [ text name ]

        angle radians =
            Format.fixed 1 (radians * 180 / pi) ++ "°"

        spec name value =
            div [ class "spec" ] [ span [] [ text name ], strong [] [ text (angle value) ] ]

        amplitude =
            config.amplitude * 180 / pi
    in
    aside [ class "bench-panel", attribute "aria-label" "Lever escapement" ]
        [ div [ class "list" ]
            ([ div [ class "caption" ]
                [ text "FOCUS"
                , button [ class "label-switch", onClick config.toggleLabels ]
                    [ text
                        (if config.labels then
                            "Hide labels"

                         else
                            "Show labels"
                        )
                    ]
                ]
             , div [ class "presets" ] (List.map (choice "lens-preset") config.lenses)
             , div [ class "caption" ] [ text "TIMING" ]
             , div [ class "segmented" ] (List.map (choice "") config.timing)
             ]
                ++ body
            )
        , div [ class "details" ]
            [ div [ class "caption" ] [ text "AMPLITUDE", span [] [ text (angle config.amplitude) ] ]
            , input
                [ A.type_ "range"
                , A.min (String.fromInt (Tuple.first config.limits))
                , A.max (String.fromInt (Tuple.second config.limits))
                , A.value (String.fromInt (round amplitude))
                , attribute "aria-label" "Balance amplitude"
                , onInput (String.toFloat >> Maybe.withDefault amplitude >> config.adjust)
                ]
                []
            , spec "Balance" config.sample.balance
            , spec "Pallet fork" config.sample.fork
            , spec "Wheel advance" config.advance
            ]
        ]


scrubber : Float -> (Float -> msg) -> Html msg
scrubber beats scrub =
    div [ class "scrubber" ]
        [ input
            [ A.type_ "range"
            , A.min "0"
            , A.max "1999"
            , A.value (String.fromInt (modBy 2000 (floor (beats * 1000))))
            , attribute "aria-label" "Scrub balance cycle"
            , onInput (String.toFloat >> Maybe.withDefault 0 >> (\v -> scrub (v / 1000)))
            ]
            []
        ]
