module Studio.Disassembly exposing (controls, labels)

import Html exposing (Html, button, div, input, span, strong, text)
import Html.Attributes as A exposing (attribute, class, disabled, title)
import Html.Events exposing (onClick, onInput)
import Studio.Format exposing (two)
import Studio.Ui exposing (icon)
import Watch.Disassembly as Plan exposing (Step)


labels : List (Html msg)
labels =
    [ span [] [ text "Isolated" ], span [] [ text "In context" ] ]


controls : List (Step part) -> Step part -> String -> Maybe String -> (Step part -> msg) -> List (Html msg)
controls steps current reference partNumber select =
    let
        detail =
            Maybe.map (\code -> "Part no. " ++ code) partNumber

        count =
            List.length steps

        arrow glyph label ordinal =
            button
                ([ class "tool", title label, attribute "aria-label" label ]
                    ++ (case Plan.at ordinal steps of
                            Just target ->
                                [ onClick (select target) ]

                            Nothing ->
                                [ disabled True ]
                       )
                )
                [ icon glyph ]

        seek value =
            String.toInt value |> Maybe.andThen (\n -> Plan.at n steps) |> Maybe.withDefault current |> select
    in
    [ div [ class "card separation" ]
        [ text "Disassembly step"
        , input
            [ A.type_ "range"
            , A.min "1"
            , A.max (String.fromInt count)
            , A.value (String.fromInt current.ordinal)
            , attribute "aria-label" "Disassembly step"
            , attribute "aria-valuetext" (String.fromInt current.ordinal ++ " of " ++ String.fromInt count ++ ": " ++ current.name ++ Maybe.withDefault "" (Maybe.map ((++) " · ") detail))
            , onInput seek
            ]
            []
        , span [ class "amount" ] [ text (two current.ordinal ++ " / " ++ two count) ]
        ]
    , div [ class "transport step-controls" ]
        [ arrow "ArrowLeft" "Previous part" (current.ordinal - 1)
        , span [ class "readout" ] [ text reference ]
        , div [ class "step-name", attribute "aria-live" "polite" ]
            [ strong [] [ text current.name ]
            , case detail of
                Just description ->
                    span [ class "part-number" ] [ text description ]

                Nothing ->
                    text ""
            ]
        , arrow "ArrowRight" "Next part" (current.ordinal + 1)
        ]
    ]
