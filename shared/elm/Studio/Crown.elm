module Studio.Crown exposing (adjust, choices, feedback, panel)

import Html exposing (Html, button, div, text)
import Html.Attributes exposing (attribute, class)
import Html.Events exposing (onClick)
import Studio.Ui as Ui exposing (spec)


choices : position -> (position -> msg) -> List ( position, String ) -> Html msg
choices =
    Ui.choices "segmented"


adjust : (Int -> msg) -> List Int -> List (Html msg)
adjust turn =
    let
        step minutes =
            let
                sign =
                    if minutes < 0 then
                        "−"

                    else
                        "+"

                label =
                    if modBy 60 minutes == 0 then
                        String.fromInt (abs minutes // 60) ++ " h"

                    else
                        String.fromInt (abs minutes) ++ " m"
            in
            button [ class "outline", onClick (turn minutes) ] [ text (sign ++ label) ]
    in
    List.map step


panel : { time : String, status : String, position : position, pull : position -> msg, detents : List ( position, String ), before : List (Html msg), actions : List (Html msg), after : List (Html msg) } -> Html msg
panel options =
    div [ class "keyless" ]
        (options.before
            ++ [ spec options.time options.status
               , choices options.position options.pull options.detents
               , div [ class "actions adjust" ] options.actions
               ]
            ++ options.after
        )


feedback : Maybe String -> Html msg
feedback message =
    case message of
        Just label ->
            div [ class "crown-feedback", attribute "role" "status" ] [ text label ]

        Nothing ->
            text ""
