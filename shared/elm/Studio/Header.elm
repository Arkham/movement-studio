module Studio.Header exposing (Options, view)

import Html exposing (Html, a, button, div, header, span, text)
import Html.Attributes exposing (attribute, class, href, rel, target, title)
import Html.Events exposing (onClick)
import Studio.Ui exposing (btn, icon, pressed, tool)


type alias Options msg =
    { masthead : Html msg
    , sidebar : msg
    , notes : msg
    , manual : Maybe { open : Bool, toggle : msg }
    , repository : Maybe String
    }


view : Maybe msg -> Options msg -> Html msg
view disassembly options =
    header []
        [ btn "tool menu" options.sidebar "Toggle side panel" [ icon "Menu" ]
        , options.masthead
        , div [ class "actions" ]
            [ tool "Info" "Reconstruction notes & specifications" options.notes
            , case disassembly of
                Nothing ->
                    text ""

                Just open ->
                    btn "outline disassembly" open "Open disassembly" [ icon "Layers", span [] [ text "Disassembly" ] ]
            , case options.manual of
                Just manual ->
                    button
                        [ class "outline"
                        , pressed manual.open
                        , attribute "aria-label" "Manual"
                        , title
                            (if manual.open then
                                "Close manual"

                             else
                                "Manual"
                            )
                        , onClick manual.toggle
                        ]
                        [ icon "BookOpen", span [] [ text "Manual" ] ]

                Nothing ->
                    text ""
            , case options.repository of
                Nothing ->
                    text ""

                Just url ->
                    a
                        [ class "outline repository"
                        , href url
                        , target "_blank"
                        , rel "noopener noreferrer"
                        , title "View source on GitHub"
                        , attribute "aria-label" "GitHub"
                        ]
                        [ icon "GitFork" ]
            ]
        ]
