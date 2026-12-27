module Studio.Ui exposing (btn, choices, facts, hints, icon, inspectionTools, masthead, notes, onDrag, orbitTools, pressed, spec, tip, toggleTool, tool, toolbar)

import Html exposing (Attribute, Html, button, div, hr, i, node, span, text)
import Html.Attributes exposing (attribute, class, classList, title)
import Html.Events exposing (on, onClick)
import Json.Decode as D
import Studio.Format as Format



-- Reject hover before it schedules an Elm view and a WebGL redraw.


onDrag : D.Decoder msg -> Attribute msg
onDrag decoder =
    on "pointermove"
        (D.field "buttons" D.int
            |> D.andThen
                (\buttons ->
                    if buttons == 0 then
                        D.fail "No pointer pressed"

                    else
                        decoder
                )
        )


masthead : List (Html msg) -> Html msg
masthead children =
    Html.a
        [ class "masthead", Html.Attributes.href "../", title "All movements", attribute "aria-label" "All movements" ]
        [ icon "ArrowLeft", div [] children ]


facts : String -> { a | jewels : Int, rate : Int } -> Html msg
facts winding profile =
    div [ class "facts" ]
        [ text (winding ++ " · " ++ String.fromInt profile.jewels ++ " jewels")
        , Html.span [ class "rate" ] [ text (" · " ++ Format.rate profile.rate) ]
        , Html.span [ class "hertz" ] [ text (" · " ++ Format.frequency profile.rate) ]
        ]


choices : String -> position -> (position -> msg) -> List ( position, String ) -> Html msg
choices classes current select options =
    let
        item ( position, label ) =
            button [ classList [ ( "chosen", position == current ) ], pressed (position == current), onClick (select position) ] [ text label ]
    in
    div [ class classes ] (List.map item options)


spec : String -> String -> Html msg
spec label value =
    div [ class "spec" ] [ span [] [ text label ], Html.strong [] [ text value ] ]


icon : String -> Html msg
icon name =
    node "ui-icon" [ attribute "name" name, attribute "aria-hidden" "true" ] []


pressed : Bool -> Attribute msg
pressed on =
    attribute "aria-pressed"
        (if on then
            "true"

         else
            "false"
        )


btn : String -> msg -> String -> List (Html msg) -> Html msg
btn c msg label body =
    button [ class c, onClick msg, title label, attribute "aria-label" label ] body


tool : String -> String -> msg -> Html msg
tool n label msg =
    btn "tool" msg label [ icon n ]


toolbar focus toggleFocus zoom items =
    div [ class "tools" ]
        (div [ class "zoom" ]
            [ tool "Plus" "Zoom in" (zoom 1.25)
            , tool "Minus" "Zoom out" (zoom 0.8)
            , hr [] []
            ]
            :: items
            ++ [ hr [] []
               , if focus then
                    tool "Minimize" "Exit focus view" toggleFocus

                 else
                    tool "Maximize" "Focus view" toggleFocus
               ]
        )


orbitTools : Bool -> msg -> (Float -> msg) -> Bool -> msg -> msg -> Html msg
orbitTools focus toggle zoom flipped flip reset =
    toolbar focus
        toggle
        zoom
        [ toggleTool "FlipVertical2" "Flip movement" flipped flip
        , tool "RotateCcw" "Reset view" reset
        ]


inspectionTools : Bool -> msg -> (Float -> msg) -> Bool -> msg -> msg -> Html msg
inspectionTools focus toggle zoom transparent ghost reset =
    toolbar focus
        toggle
        zoom
        [ toggleTool "Eye" "X-ray" transparent ghost
        , tool "RotateCcw" "Reset view" reset
        ]


notes : String -> msg -> List (Html msg) -> Html msg
notes heading close details =
    div [ class "notes" ]
        [ button [ class "veil", onClick close, attribute "aria-label" "Dismiss" ] []
        , div [ class "card details" ] (div [ class "caption" ] [ text heading, tool "X" "Close" close ] :: details)
        ]


toggleTool glyph label on action =
    button [ classList [ ( "tool", True ), ( "active", on ) ], onClick action, title label, attribute "aria-label" label, pressed on ] [ icon glyph ]


hints drag =
    tip drag
        [ span [ class "wheel" ] [ icon "Mouse", text "Scroll to zoom" ]
        , span [ class "pinch" ] [ text "Pinch to zoom" ]
        ]


tip action zoom =
    div [ class "hints" ] (icon "Move3d" :: text action :: i [] [] :: zoom)
