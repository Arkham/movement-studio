module Studio.Overlay exposing (Mode(..), Msg(..), Pair, Source(..), State, dock, initial, panel, picker, update)

import Html exposing (Html, a, aside, button, div, input, p, span, text)
import Html.Attributes exposing (attribute, class, classList, href, target, type_, value)
import Html.Events exposing (onClick, onInput)
import Studio.Format as Format
import Studio.Picker as Picker
import Studio.Ui as Ui exposing (pressed)


type alias Pair =
    { id : String, title : String, detail : String, source : Source }


type Source
    = Link String String
    | Supplied


type Mode
    = Fade
    | Edges
    | Colour


type alias State frame =
    { pair : Pair, mode : Mode, opacity : Int, zoomed : Bool, frame : frame }


initial : (String -> frame) -> Pair -> State frame
initial scene pair =
    State pair Fade 50 False (scene pair.id)


type Msg
    = Choose Pair
    | Show Mode
    | Blend Int
    | Zoom


update : (String -> frame) -> Msg -> State frame -> State frame
update scene msg state =
    case msg of
        Choose pair ->
            { state | pair = pair, zoomed = False, frame = scene pair.id }

        Show mode ->
            { state | mode = mode }

        Blend amount ->
            { state | opacity = clamp 0 100 amount }

        Zoom ->
            { state | zoomed = not state.zoomed }


panel : List Pair -> State frame -> Html Msg
panel pairs state =
    let
        row i pair =
            div [ classList [ ( "row", True ), ( "active", pair == state.pair ) ] ]
                [ button [ class "part", onClick (Choose pair), pressed (pair == state.pair) ]
                    [ span [ class "pair-number" ] [ text (Format.two (i + 1)) ], text pair.title ]
                ]
    in
    aside [ class "overlay-panel", attribute "aria-label" "Photo overlays" ]
        [ div [ class "list" ] (div [ class "caption" ] [ text "PHOTOS · REFERENCE" ] :: List.indexedMap row pairs)
        , div [ class "overlay-note" ]
            [ div [ class "caption" ] [ text state.pair.title ]
            , p [] [ text state.pair.detail ]
            , p [] [ text "Alignment is approximate. Lighting and the positions of moving parts can differ." ]
            , case state.pair.source of
                Supplied ->
                    text "Supplied photograph"

                Link label url ->
                    a [ href url, target "_blank", attribute "rel" "noopener" ] [ text (label ++ " ↗") ]
            ]
        ]


picker : List Pair -> State frame -> Html Msg
picker pairs state =
    let
        pick id =
            List.filter (\pair -> pair.id == id) pairs |> List.head |> Maybe.withDefault state.pair |> Choose
    in
    Picker.view "Comparison" pick state.pair.id [ ( "", List.map (\pair -> ( pair.id, pair.title )) pairs ) ]


controls : State frame -> Html Msg
controls state =
    let
        toggle mode label =
            button [ onClick (Show mode), pressed (mode == state.mode), classList [ ( "chosen", mode == state.mode ) ] ] [ text label ]
    in
    div [ class "card overlay-controls" ]
        [ div [ class "control-row" ]
            [ div [ class "segmented" ] [ toggle Fade "Fade", toggle Edges "Edges", toggle Colour "Red / cyan" ]
            , button [ class "readout", onClick Zoom, pressed state.zoomed, attribute "title" "Zoom and drag to pan" ]
                [ text
                    (if state.zoomed then
                        "Fit"

                     else
                        "2×"
                    )
                ]
            ]
        , if state.mode == Fade then
            div [ class "control-row" ]
                [ button [ class "end", onClick (Blend 0) ] [ text "Photo" ]
                , input [ type_ "range", attribute "aria-label" "Model opacity", value (String.fromInt state.opacity), onInput (String.toInt >> Maybe.withDefault 50 >> Blend) ] []
                , button [ class "end", onClick (Blend 100) ] [ text "Model" ]
                , button [ class "readout", attribute "title" "Reset to 50%", onClick (Blend 50) ] [ text (String.fromInt state.opacity ++ "%") ]
                ]

          else
            div [ class "control-row overlay-legend" ] [ span [] [ text "Red · photo" ], span [] [ text "Cyan · model" ] ]
        ]


tip : State frame -> ( String, String )
tip state =
    if state.zoomed then
        ( "Drag to pan", "Fit to zoom out" )

    else if state.mode == Fade then
        ( "Slide to compare", "2× to zoom in" )

    else
        ( "Red and cyan mark differences", "2× to zoom in" )


dock : (Msg -> msg) -> State frame -> List (Html msg)
dock wrap state =
    let
        ( action, zoom ) =
            tip state
    in
    [ Html.map wrap (controls state), Ui.tip action [ text zoom ] ]
