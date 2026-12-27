port module Studio.Shell exposing (History(..), Screen, Shortcut(..), application, clock, deltaMs, focus, packedStage, sidebar, timed)

import Browser
import Browser.Events
import Html exposing (Html, button, div, main_)
import Html.Attributes exposing (class, classList)
import Html.Events exposing (onClick)
import Json.Decode as D
import Studio.Disassembly as Guide
import Studio.Exploded as Exploded
import Studio.Header as Header
import Studio.Navigation as Navigation
import Time


port pushTab : String -> Cmd msg


port replaceTab : String -> Cmd msg


port popTab : (String -> msg) -> Sub msg


type History
    = Push
    | Replace
    | Restore


type Shortcut
    = Escape
    | Move Int


type alias App flags model msg =
    { capabilities : Navigation.Capabilities
    , slug : flags -> String
    , init : Navigation.Page -> flags -> ( model, Cmd msg )
    , update : msg -> model -> ( model, Cmd msg )
    , view : model -> Screen msg
    , subscriptions : model -> Sub msg
    , page : model -> Navigation.Page
    , history : msg -> History
    , restore : Navigation.Page -> msg
    , shortcut : model -> Shortcut -> Maybe msg
    }


application : App flags { model | focus : Bool, sidebar : Bool } msg -> Program flags { model | focus : Bool, sidebar : Bool } msg
application app =
    let
        -- One user action can dispatch multiple internal messages. Only the
        -- final destination belongs in history, never a popstate replay.
        update msg model =
            let
                ( next, cmd ) =
                    app.update msg model

                route =
                    Navigation.route (app.page next)
            in
            if not (Navigation.supports app.capabilities (app.page next)) then
                ( model, Cmd.none )

            else if route == Navigation.route (app.page model) then
                ( next, cmd )

            else
                case app.history msg of
                    Push ->
                        ( next, Cmd.batch [ cmd, pushTab route ] )

                    Replace ->
                        ( next, Cmd.batch [ cmd, replaceTab route ] )

                    Restore ->
                        ( next, cmd )
    in
    Browser.element
        { init = \flags -> app.init (Navigation.resolve app.capabilities (app.slug flags)) flags
        , view = \model -> view app.capabilities (app.page model) model (app.view model)
        , update = update
        , subscriptions = \model -> Sub.batch [ app.subscriptions model, popTab (Navigation.resolve app.capabilities >> app.restore), Browser.Events.onKeyDown (shortcuts (app.shortcut model)) ]
        }


shortcuts : (Shortcut -> Maybe msg) -> D.Decoder msg
shortcuts action =
    let
        decode key tag =
            case key of
                "Escape" ->
                    Just Escape

                "ArrowLeft" ->
                    if ownsArrows tag then
                        Nothing

                    else
                        Just (Move -1)

                "ArrowRight" ->
                    if ownsArrows tag then
                        Nothing

                    else
                        Just (Move 1)

                _ ->
                    Nothing

        ownsArrows tag =
            List.member tag [ "INPUT", "SELECT", "TEXTAREA" ]
    in
    D.map2 decode (D.field "key" D.string) (D.at [ "target", "tagName" ] D.string)
        |> D.andThen (Maybe.andThen action >> Maybe.map D.succeed >> Maybe.withDefault (D.fail "Unbound key"))


deltaMs : Maybe Time.Posix -> Time.Posix -> Float
deltaMs previous now =
    case previous of
        Just stamp ->
            toFloat (clamp 0 250 (Time.posixToMillis now - Time.posixToMillis stamp))

        Nothing ->
            0


clock : Bool -> (Time.Posix -> msg) -> msg -> Sub msg
clock active tick refresh =
    Sub.batch
        [ Time.every 60000 (always refresh)
        , Browser.Events.onVisibilityChange (always refresh)
        , if active then
            Browser.Events.onAnimationFrame tick

          else
            Sub.none
        ]



-- Resuming a paused study must not replay its idle interval.


timed active update msg model =
    let
        ( next, cmd ) =
            update msg model
    in
    if active next then
        ( next, cmd )

    else
        ( { next | lastFrame = Nothing }, cmd )


sidebar m =
    { m | sidebar = not m.sidebar }


focus m =
    { m | focus = not m.focus, sidebar = False }


packedStage location parts hover inspect =
    let
        labels =
            case location of
                Navigation.Exploded Exploded.Tray ->
                    Exploded.badges hover inspect parts

                Navigation.Exploded Exploded.Sequence ->
                    Guide.labels

                _ ->
                    []
    in
    div [ Html.Attributes.id "stage" ]
        [ Html.node "watch-stage" [ Html.Attributes.id "viewport" ] []
        , div [ Html.Attributes.id "labels", class "comparison-labels" ] labels
        ]


type alias Screen msg =
    { header : Header.Options msg
    , select : Navigation.Page -> msg
    , playing : Bool
    , comparing : Bool
    , panel : Html msg
    , stage : Html msg
    , hud : List (Html msg)
    , picker : Html msg
    , tools : Html msg
    , dock : List (Html msg)
    , extras : List (Html msg)
    }


view features location m page =
    let
        sequence =
            location == Navigation.Exploded Exploded.Sequence

        guide =
            if Navigation.supports features (Navigation.Exploded Exploded.Sequence) then
                Just (page.select (Navigation.Exploded Exploded.Sequence))

            else
                Nothing
    in
    div
        [ classList
            [ ( "app", True )
            , ( "mesh-mode", location == Navigation.Meshing )
            , ( "bench-mode", location == Navigation.Escapement )
            , ( "overlay-mode", location == Navigation.Overlay )
            , ( "cad-mode", Navigation.inspection location )
            , ( "construction", Navigation.construction location )
            , ( "tray-mode", location == Navigation.Exploded Exploded.Tray )
            , ( "part-mode", sequence || location == Navigation.CadPart )
            , ( "split-mode", sequence )
            , ( "comparing", page.comparing )
            , ( "open", m.sidebar )
            , ( "focus", m.focus )
            , ( "paused", not page.playing )
            ]
        ]
        ([ Header.view guide page.header
         , page.panel
         , button [ class "scrim", onClick page.header.sidebar ] []
         , main_ []
            (page.stage
                :: page.hud
                ++ [ div [ class "deck" ] [ Navigation.view features location page.select, page.picker ]
                   , page.tools
                   , div [ class "dock" ] page.dock
                   ]
            )
         ]
            ++ page.extras
        )
