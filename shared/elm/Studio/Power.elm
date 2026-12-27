module Studio.Power exposing (button, panel)

import Html exposing (Html, div, input, span, strong, text)
import Html.Attributes exposing (attribute, class, step, style, type_, value)
import Html.Events exposing (onInput)
import Studio.Format as Format
import Studio.Ui exposing (btn, spec)


button : Float -> Float -> msg -> Html msg
button reserve capacity action =
    btn "reserve-button"
        action
        "Estimated power reserve · adjust winding"
        [ span [ class "reserve-track" ] [ span [ style "width" (String.fromFloat (100 * reserve / capacity) ++ "%") ] [] ]
        , text (Format.hours reserve)
        ]


panel : Float -> Float -> { a | currentTorqueMNm : Float, currentTurns : Float, usableTurns : Float, escapeEnergyPerBeatNJ : Float, balanceEnergyPerBeatNJ : Float } -> { charging : String, adjust : String -> msg, details : List (Html msg), actions : List (Html msg), notes : List (Html msg) } -> Html msg
panel reserve capacity ms options =
    let
        fmt1 v =
            String.fromFloat (toFloat (round (v * 10)) / 10)

        fmt2 v =
            String.fromFloat (toFloat (round (v * 100)) / 100)
    in
    div [ class "power-panel" ]
        ([ div [ class "spec reserve" ] [ span [] [ text "Reserve" ], strong [] [ text (Format.reserveTime reserve) ] ]
         , input [ type_ "range", Html.Attributes.min "0", Html.Attributes.max (String.fromFloat capacity), step "1", value (String.fromInt (round reserve)), attribute "aria-label" "Mainspring reserve in seconds", onInput options.adjust ] []
         , spec "Charging" options.charging
         , spec "Torque" (fmt2 ms.currentTorqueMNm ++ " mN·m")
         , spec "Turns" (fmt1 ms.currentTurns ++ " of " ++ fmt1 ms.usableTurns)
         , spec "Energy per beat" (fmt1 ms.escapeEnergyPerBeatNJ ++ " nJ")
         , spec "To balance" (fmt1 ms.balanceEnergyPerBeatNJ ++ " nJ")
         ]
            ++ options.details
            ++ [ div [ class "segmented" ] options.actions ]
            ++ options.notes
        )
