module Manual exposing (Msg(..), State, follow, initial, isOpen, pinned, update, view)

import Catalogue
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (on, onClick, onInput, preventDefaultOn)
import Html.Keyed
import Json.Decode as D
import Json.Encode as E
import Studio.Ui exposing (onDrag)


type alias ViewPan =
    { zoom : Float, x : Float, y : Float, drag : Maybe ( Float, Float ) }


defaultPan : ViewPan
defaultPan =
    { zoom = 1, x = 0, y = 0, drag = Nothing }


type State
    = Closed
    | Info
    | Preview Int ViewPan
    | Failure String


initial : State
initial =
    Closed


pinned state =
    case state of
        Preview _ _ ->
            True

        _ ->
            False


follow stepNumber state =
    case state of
        Preview _ pan ->
            Preview (Catalogue.page stepNumber) pan

        _ ->
            state


isOpen state =
    state /= Closed


type Msg
    = Close
    | Notes
    | Open Int
    | Wheel Float
    | Grab Float Float
    | Drag Float Float
    | Release
    | Error String
    | Inspect Int


update : Msg -> State -> State
update msg state =
    case ( msg, state ) of
        ( Close, _ ) ->
            Closed

        ( Notes, _ ) ->
            Info

        ( Open n, _ ) ->
            Preview n defaultPan

        ( Wheel dy, Preview n pan ) ->
            let
                nextZoom =
                    clamp 1.0 5.0 (pan.zoom * e ^ (-dy * 0.0022))

                ratio =
                    nextZoom / pan.zoom
            in
            if nextZoom <= 1.01 then
                Preview n { pan | zoom = 1.0, x = 0, y = 0 }

            else
                Preview n { pan | zoom = nextZoom, x = pan.x * ratio, y = pan.y * ratio }

        ( Grab x y, Preview n pan ) ->
            Preview n { pan | drag = Just ( x, y ) }

        ( Drag x y, Preview n pan ) ->
            case pan.drag of
                Just ( px, py ) ->
                    Preview n { pan | x = pan.x + (x - px), y = pan.y + (y - py), drag = Just ( x, y ) }

                Nothing ->
                    state

        ( Release, Preview n pan ) ->
            Preview n { pan | drag = Nothing }

        ( Error problem, Preview _ _ ) ->
            Failure problem

        _ ->
            state


page : Int -> Html Msg
page n =
    node "pdf-page"
        [ property "pageNumber" (E.int n)
        , on "pdf-error" (D.field "detail" (D.map Error D.string))
        ]
        []


para s =
    p [] [ text s ]


pageNav current =
    let
        pages =
            [ "Specifications"
            , "Dial-side parts"
            , "Bridge-side parts"
            , "Screws, jewels and tubes"
            , "Parts notes and winding"
            , "Reduction wheel and stem"
            ]

        count =
            List.length pages

        choice i label =
            option [ selected (current == i + 1), value (String.fromInt (i + 1)) ]
                [ text (String.fromInt (i + 1) ++ " / " ++ String.fromInt count ++ " · " ++ label) ]

        arrow label glyph n =
            button [ class "gold", title label, attribute "aria-label" label, disabled (n < 1 || n > count), onClick (Open n) ] [ text glyph ]
    in
    div [ class "guide-nav" ]
        [ arrow "Previous page" "‹" (current - 1)
        , select [ class "part-select", attribute "aria-label" "Manual page", onInput (String.toInt >> Maybe.withDefault current >> Open) ] (List.indexedMap choice pages)
        , arrow "Next page" "›" (current + 1)
        ]


view : Int -> State -> Html Msg
view selectedStep state =
    let
        modal heading children =
            div [ class "veil" ]
                [ button [ class "backdrop", attribute "aria-label" "Dismiss", onClick Close ] []
                , section
                    [ class "dialog"
                    , attribute "role" "dialog"
                    , attribute "aria-modal" "true"
                    , attribute "aria-label" heading
                    ]
                    (div [ class "head" ] [ h2 [] [ text heading ], button [ class "tool", attribute "aria-label" "Close", onClick Close ] [ text "×" ] ] :: children)
                ]
    in
    case state of
        Closed ->
            text ""

        Info ->
            modal "Reconstruction notes"
                [ para "Seiko’s 7009A guide specifies a 27.4 mm outside diameter, 4.9 mm height, 17 jewels and 21,600 vibrations per hour on page 1. The assembly groups follow the dial and train diagrams on pages 2–3."
                , para "The balance model integrates spring motion, friction and impulse work. Wheel profiles, tooth counts, inertia, Q, clearances and the 40-hour reserve are estimates. This is not a manufacturing drawing or a full contact simulation."
                , para "In Escapement → Dynamics, drag and release the brass rim, cut impulse, or adjust friction. In Back, select Automatic winding and spin the weight to charge the spring. The speaker plays synthesized impacts."
                , a [ href "https://museum.seiko.co.jp/en/knowledge/trivia04/", target "_blank", rel "noopener" ] [ text "Seiko Museum · Magic Lever ↗" ]
                ]

        Failure problem ->
            modal "Could not open the service manual"
                [ pre [] [ text problem ] ]

        Preview n pan ->
            let
                markers =
                    Catalogue.markers n selectedStep Inspect

                transform =
                    "translate("
                        ++ String.fromFloat pan.x
                        ++ "px, "
                        ++ String.fromFloat pan.y
                        ++ "px) scale("
                        ++ String.fromFloat pan.zoom
                        ++ ")"
            in
            section [ class "manual-pane" ]
                [ div [ class "manual-head" ]
                    [ span [] [ text "Service manual" ]
                    , button [ class "tool", onClick Close, title "Close PDF", attribute "aria-label" "Close PDF" ] [ text "×" ]
                    ]
                , Html.Keyed.node "div"
                    [ class "sheet" ]
                    [ ( String.fromInt n
                      , div
                            [ classList [ ( "paper", True ), ( "dragging", pan.drag /= Nothing ) ]
                            , preventDefaultOn "wheel" (D.map (\dy -> ( Wheel dy, True )) (D.field "deltaY" D.float))
                            , on "pointerdown" (D.map2 Grab (D.field "clientX" D.float) (D.field "clientY" D.float))
                            , onDrag (D.map2 Drag (D.field "clientX" D.float) (D.field "clientY" D.float))
                            , on "pointerup" (D.succeed Release)
                            , on "pointerleave" (D.succeed Release)
                            , on "pointercancel" (D.succeed Release)
                            ]
                            [ div [ class "document", style "transform" transform ] (page n :: markers) ]
                      )
                    ]
                , pageNav n
                ]
