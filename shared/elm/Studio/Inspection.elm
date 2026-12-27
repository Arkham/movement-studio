module Studio.Inspection exposing (Control(..), SectionAxis(..), Tab(..), axisName, badge, controlName, controls, level, panel, section, stackRow, tabName, tabs)

import Html exposing (Html, aside, button, div, input, span, strong, text)
import Html.Attributes as A exposing (attribute, class)
import Html.Events exposing (onClick, onInput)
import Studio.Format exposing (fixed)
import Studio.Ui as Ui


type Tab
    = Overview
    | Stack
    | Tolerances
    | Parts


type Control
    = Section
    | Cycle
    | Crown


type SectionAxis
    = Off
    | AxisX
    | AxisY
    | AxisZ


tabName tab =
    case tab of
        Overview ->
            "Report"

        Stack ->
            "Stack"

        Tolerances ->
            "Lab"

        Parts ->
            "Parts"


controlName control =
    case control of
        Section ->
            "Section"

        Cycle ->
            "Cycle"

        Crown ->
            "Crown"


axisName axis =
    case axis of
        AxisX ->
            "X"

        AxisY ->
            "Y"

        AxisZ ->
            "Z"

        Off ->
            "Off"


tabs =
    List.map (\t -> ( t, tabName t )) [ Overview, Stack, Tolerances, Parts ]


controls =
    List.map (\c -> ( c, controlName c )) [ Section, Cycle, Crown ]


panel : page -> (page -> msg) -> List ( page, String ) -> List (Html msg) -> List (Html msg) -> Html msg
panel selected change pages body footer =
    aside [ class "cad-panel", attribute "aria-label" "Assembly inspection" ]
        ([ div [ class "cad-tabs" ] [ Ui.choices "segmented" selected change pages ]
         , div [ class "cad-body" ] body
         ]
            ++ footer
        )


badge : Maybe Bool -> Html msg
badge status =
    let
        label =
            case status of
                Just True ->
                    "pass"

                Just False ->
                    "fail"

                Nothing ->
                    "unknown"
    in
    span [ class ("badge " ++ label) ] [ text (String.toUpper label) ]


level : Maybe Bool -> String -> String -> Html msg
level status title detail =
    div [ class "level-row" ]
        [ div [] [ div [ class "level-name" ] [ text title ], div [ class "level-detail" ] [ text detail ] ]
        , badge status
        ]


stackRow : msg -> String -> String -> String -> Html msg
stackRow action name description measurement =
    button [ class "stack-row", onClick action ]
        [ div [ class "stack-name" ] [ text name ]
        , div [ class "stack-vals" ] [ span [] [ text description ], strong [] [ text measurement ] ]
        ]


section : { active : SectionAxis, select : SectionAxis -> msg, limits : ( Float, Float ), position : Float, step : Float, precision : Int, move : String -> msg, actions : List (Html msg) } -> List (Html msg)
section config =
    let
        ( lo, hi ) =
            config.limits
    in
    Ui.choices "segmented axes"
        config.active
        config.select
        (List.map (\axis -> ( axis, axisName axis )) [ Off, AxisX, AxisY, AxisZ ])
        :: (if config.active == Off then
                [ span [ class "note" ] [ text "Slice along an axis" ] ]

            else
                [ input [ A.type_ "range", A.min (String.fromFloat lo), A.max (String.fromFloat hi), A.step (String.fromFloat config.step), A.value (String.fromFloat config.position), attribute "aria-label" "Section plane position in mm", onInput config.move ] []
                , span [ class "readout" ] [ text (fixed config.precision config.position ++ " mm") ]
                ]
                    ++ config.actions
           )
