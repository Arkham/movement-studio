module Studio.Exploded exposing (Modes, Section(..), badges, hint, panel, separation, study, switch)

import Html exposing (Html, aside, button, div, option, select, span, text)
import Html.Attributes exposing (attribute, class, classList, disabled, selected, title, value)
import Html.Events exposing (onBlur, onClick, onFocus, onInput, onMouseEnter, onMouseLeave)
import Studio.Format exposing (two)
import Studio.Ui exposing (pressed)
import Watch.Disassembly exposing (Step)


type Section
    = Stack
    | Tray
    | Sequence


type alias Modes msg =
    { active : Section, stack : msg, tray : msg, sequence : msg }


choices modes =
    [ ( Stack, "Complete stack", modes.stack )
    , ( Tray, "Numbered tray", modes.tray )
    , ( Sequence, "Disassembly", modes.sequence )
    ]


switch : Modes msg -> Html msg
switch modes =
    let
        choice ( section, label, action ) =
            button [ classList [ ( "chosen", modes.active == section ) ], pressed (modes.active == section), onClick action ] [ text label ]
    in
    div [ class "segmented assembly-switch" ] (List.map choice (choices modes))


separation : Int -> (Int -> msg) -> Html msg
separation amount adjust =
    div [ class "card separation" ]
        [ span [] [ text "Separation" ]
        , Html.input [ Html.Attributes.type_ "range", Html.Attributes.min "0", Html.Attributes.max "100", value (String.fromInt amount), attribute "aria-label" "Separation", onInput (String.toInt >> Maybe.withDefault amount >> adjust) ] []
        , span [ class "amount" ] [ text (String.fromInt amount ++ "%") ]
        ]


study : String -> String -> Html msg
study label content =
    div [ class "study-card" ] [ div [ class "caption" ] [ text label ], div [ class "desc" ] [ text content ] ]


type alias Panel part msg =
    { modes : Modes msg
    , steps : List (Step part)
    , current : Maybe Int
    , reference : Step part -> String
    , inspect : Int -> msg
    , metal : Bool
    , finish : Bool -> msg
    }


panel : Panel { a | number : Int, name : String } msg -> Html msg -> Html msg -> Html msg
panel config info details =
    let
        mode =
            config.modes.active

        row i ( section, label, action ) =
            button
                [ classList [ ( "pair", True ), ( "chosen", section == mode ) ]
                , attribute "aria-label" label
                , pressed (section == mode)
                , onClick action
                ]
                [ text label, span [] [ text (two (i + 1)) ] ]

        optionFor step =
            option [ value (String.fromInt step.first.number), selected (Just step.first.number == config.current) ]
                [ text (config.reference step ++ "   " ++ step.name) ]

        browse =
            select [ class "part-select", attribute "aria-label" "Browse disassembly steps", onInput (String.toInt >> Maybe.withDefault 1 >> config.inspect) ]
                (option [ disabled True, selected (config.current == Nothing) ] [ text "Browse disassembly steps" ] :: List.map optionFor config.steps)

        choice metal name =
            button [ classList [ ( "chosen", metal == config.metal ) ], pressed (metal == config.metal), onClick (config.finish metal) ] [ text name ]

        description =
            case mode of
                Stack ->
                    study "Assembly axis" "Adjust separation or drag to orbit. Select a part to compare it with its place in the movement."

                Tray ->
                    study "Disassembly order" "Select a numbered part to inspect it. Parts are scaled individually in the tray."

                Sequence ->
                    info
    in
    aside [ class "pair-panel build-panel", attribute "aria-label" "Exploded view" ]
        [ div [ class "list" ]
            (div [ class "caption" ] [ text "ASSEMBLIES · EXPLODED" ]
                :: List.indexedMap row (choices config.modes)
                ++ [ browse, description ]
            )
        , case mode of
            Stack ->
                div [ class "details" ] [ div [ class "caption" ] [ text "FINISH" ], div [ class "segmented" ] [ choice False "Illustration", choice True "Metal" ] ]

            Tray ->
                text ""

            Sequence ->
                details
        ]


badges : (Int -> msg) -> (Int -> msg) -> List { a | number : Int, name : String } -> List (Html msg)
badges over inspect parts =
    let
        badge p =
            button
                [ class "number"
                , title (two p.number ++ " · " ++ p.name)
                , attribute "aria-label" (two p.number ++ " " ++ p.name)
                , onMouseEnter (over p.number)
                , onMouseLeave (over 0)
                , onFocus (over p.number)
                , onBlur (over 0)
                , onClick (inspect p.number)
                ]
                [ span [] [ text (two p.number) ] ]
    in
    List.map badge parts


hint : Int -> List { a | number : Int, name : String } -> Html msg
hint hover parts =
    div [ class "hints" ]
        [ text
            (parts
                |> List.filter (\p -> p.number == hover)
                |> List.head
                |> Maybe.map (\p -> two p.number ++ " · " ++ p.name)
                |> Maybe.withDefault "Select a number to inspect a component"
            )
        ]
