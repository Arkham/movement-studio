port module Studio.Viewer exposing (Config, Entry, application)

{-| An assembly is useful before it has a working train, drive or escapement.
The viewer only requires numbered parts in removal order.
-}

import Html exposing (div, h1, text)
import Html.Attributes exposing (class)
import Studio.Disassembly as Guide
import Studio.Exploded as Exploded
import Studio.Format exposing (two)
import Studio.Layers as Layers
import Studio.Navigation as Navigation
import Studio.Shell as Shell
import Studio.Ui as Ui
import Watch.Disassembly as Plan


type alias Entry =
    { number : Int, name : String, id : String }


type alias Config =
    { name : String, summary : String, repository : Maybe String, group : Entry -> Entry -> Maybe String }


type alias Flags =
    { parts : List Entry, tab : String }


type alias Step =
    Plan.Step Entry


type Mode
    = Face Bool
    | Stack
    | Tray
    | Sequence Step


type alias Model =
    { parts : List Entry, steps : List Step, mode : Mode, layers : Layers.State, sidebar : Bool, focus : Bool, notes : Bool, spread : Int, metal : Bool, hover : Int, reverse : Bool }


type Msg
    = Go Mode
    | Restore Navigation.Page
    | Select String
    | Toggle String
    | Inspect Int
    | Orbit { x : Float, y : Float }
    | Hover Int
    | Spread Int
    | Finish Bool
    | Camera Float
    | Flip
    | Sidebar
    | Focus
    | Notes
    | Escape


port render : { mode : String, dial : Bool, spread : Int, metal : Bool, visible : List String, selected : List String, layer : String } -> Cmd msg


port camera : Float -> Cmd msg


port orbit : ({ x : Float, y : Float } -> msg) -> Sub msg


port picked : (Int -> msg) -> Sub msg


page mode =
    case mode of
        Face dial ->
            Navigation.face dial

        Stack ->
            Navigation.Exploded Exploded.Stack

        Tray ->
            Navigation.Exploded Exploded.Tray

        Sequence _ ->
            Navigation.Exploded Exploded.Sequence


modeFor steps destination =
    case destination of
        Navigation.Dial ->
            Face True

        Navigation.Exploded Exploded.Sequence ->
            Plan.at 1 steps |> Maybe.map Sequence |> Maybe.withDefault Stack

        Navigation.Exploded Exploded.Tray ->
            Tray

        Navigation.Exploded Exploded.Stack ->
            Stack

        _ ->
            Face False


send m =
    let
        ( mode, visible, selected ) =
            case m.mode of
                Sequence step ->
                    ( "sequence", Plan.remaining step m.steps, Plan.members step )

                Stack ->
                    ( "stack", m.parts, [] )

                Tray ->
                    ( "tray", m.parts, [] )

                Face _ ->
                    ( "face", List.filter (\p -> not (Layers.isHidden p.id m.layers)) m.parts, [] )
    in
    ( m, render { mode = mode, dial = (m.mode == Face True) /= m.reverse, spread = m.spread, metal = m.metal, visible = List.map .id visible, selected = List.map .id selected, layer = m.layers.selection } )


update msg m =
    case msg of
        Go mode ->
            send { m | mode = mode, layers = Layers.navigate (page m.mode) (page mode) m.layers, sidebar = False, notes = False, hover = 0, reverse = False }
                |> Tuple.mapSecond (\cmd -> Cmd.batch [ cmd, camera 0 ])

        Restore destination ->
            update (Go (modeFor m.steps destination)) m

        Select key ->
            send { m | layers = Layers.select (List.map .id m.parts) key m.layers, sidebar = False }

        Toggle key ->
            send { m | layers = Layers.toggle key m.layers }

        Orbit angles ->
            case m.mode of
                Face dial ->
                    let
                        side =
                            Navigation.dialSide dial angles
                    in
                    if side == dial then
                        ( m, Cmd.none )

                    else
                        -- Keep the camera basis fixed during the drag.
                        ( { m | mode = Face side, reverse = not m.reverse }, Cmd.none )

                _ ->
                    ( m, Cmd.none )

        Inspect n ->
            case Plan.find n m.steps of
                Just step ->
                    update (Go (Sequence step)) m

                Nothing ->
                    ( m, Cmd.none )

        Hover n ->
            ( { m | hover = n }, Cmd.none )

        Spread n ->
            send { m | spread = n }

        Finish metal ->
            send { m | metal = metal }

        Camera scale ->
            if scale == 0 then
                send { m | reverse = False } |> Tuple.mapSecond (\cmd -> Cmd.batch [ cmd, camera 0 ])

            else
                ( m, camera scale )

        Flip ->
            case m.mode of
                Face dial ->
                    update (Go (Face (not dial))) m

                _ ->
                    send { m | reverse = not m.reverse }

        Sidebar ->
            ( Shell.sidebar m, Cmd.none )

        Focus ->
            ( Shell.focus m, Cmd.none )

        Notes ->
            ( { m | notes = not m.notes }, Cmd.none )

        Escape ->
            ( { m | sidebar = False, focus = False, notes = False }, Cmd.none )


shortcut m key =
    case ( key, m.mode ) of
        ( Shell.Escape, _ ) ->
            Just Escape

        ( Shell.Move by, Sequence step ) ->
            if m.notes then
                Nothing

            else
                Plan.at (step.ordinal + by) m.steps |> Maybe.map (Sequence >> Go)

        _ ->
            Nothing


view config m =
    let
        current =
            case m.mode of
                Sequence step ->
                    Just step

                _ ->
                    Nothing

        start =
            Go (modeFor m.steps (Navigation.Exploded Exploded.Sequence))

        modes =
            { active =
                case m.mode of
                    Sequence _ ->
                        Exploded.Sequence

                    Tray ->
                        Exploded.Tray

                    _ ->
                        Exploded.Stack
            , stack = Go Stack
            , tray = Go Tray
            , sequence = start
            }

        reference step =
            two step.first.number

        panel =
            case m.mode of
                Face dial ->
                    Html.aside []
                        [ Layers.view dial m.layers Select Toggle (List.map (\part -> { id = part.id, name = part.name, icon = "Box" }) m.parts)
                        , div [ class "details" ] [ Ui.btn "outline" (Go Stack) "Exploded view" [ Ui.icon "Layers", text "Exploded" ] ]
                        ]

                _ ->
                    Exploded.panel
                        { modes = modes, steps = m.steps, current = Maybe.map (.first >> .number) current, reference = reference, inspect = Inspect, metal = m.metal, finish = Finish }
                        (Exploded.study "Disassembly" "Compare the isolated component with its place in the assembly.")
                        (div [ class "details" ] [ text (Maybe.map .name current |> Maybe.withDefault "") ])

        controls items =
            div [ class "paired" ] (items ++ [ Exploded.switch modes ])

        hint =
            Ui.hints "Drag to rotate"

        dock =
            case m.mode of
                Sequence step ->
                    [ controls (Guide.controls m.steps step (reference step) Nothing (Sequence >> Go)), hint ]

                Stack ->
                    [ controls [ Exploded.separation m.spread Spread ], hint ]

                Tray ->
                    [ controls [], Exploded.hint m.hover m.parts ]

                Face _ ->
                    [ hint ]
    in
    { select = modeFor m.steps >> Go
    , playing = False
    , comparing = False
    , header = { masthead = Ui.masthead [ h1 [] [ text config.name ], div [ class "facts" ] [ text config.summary ] ], sidebar = Sidebar, notes = Notes, manual = Nothing, repository = config.repository }
    , panel = panel
    , stage = Shell.packedStage (page m.mode) m.parts Hover Inspect
    , hud = []
    , picker = text ""
    , tools =
        if m.mode == Tray then
            text ""

        else
            Ui.orbitTools m.focus
                Focus
                Camera
                (if Navigation.assembly (page m.mode) then
                    m.mode == Face True

                 else
                    m.reverse
                )
                Flip
                (Camera 0)
    , dock = dock
    , extras =
        if m.notes then
            [ Ui.notes config.name Notes [ text config.summary, Ui.spec "Components" (String.fromInt (List.length m.parts)) ] ]

        else
            []
    }


application : Config -> Program Flags Model Msg
application config =
    Shell.application
        { capabilities = Navigation.capabilities Navigation.Dial [ Navigation.Back, Navigation.Exploded Exploded.Stack ]
        , slug = .tab
        , init =
            \destination flags ->
                let
                    steps =
                        Plan.plan config.group flags.parts
                in
                send (Model flags.parts steps (modeFor steps destination) Layers.initial False False False 82 True 0 False)
        , update = update
        , view = view config
        , subscriptions = always (Sub.batch [ picked Inspect, orbit Orbit ])
        , shortcut = shortcut
        , page = .mode >> page
        , restore = Restore
        , history =
            \msg ->
                case msg of
                    Restore _ ->
                        Shell.Restore

                    Orbit _ ->
                        Shell.Replace

                    _ ->
                        Shell.Push
        }
