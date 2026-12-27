module Main exposing (main)

import Acoustics
import Bench
import Catalogue
import Crown
import Disassembly
import Dynamics
import Exploded
import Inspection as CadInspection
import Manual
import Mesh
import Presentation
import Profile
import References
import Session exposing (Display(..), Inspection(..), Model, Msg(..), activeTab, elapsed, exploded, init, isMesh, layerIds, orderedParts, sequence)
import Simulation exposing (refresh, setBench, sync, wantsFrames, withViewport)
import Studio.Exploded as Exhibit
import Studio.Layers as Layers
import Studio.Meshing as Meshing
import Studio.Navigation as Navigation
import Studio.Overlay as Overlay
import Studio.Shell as Shell
import Time
import Viewport
import Watch.Acoustics as Sound
import Watch.Disassembly as Plan


history msg =
    case msg of
        RestoreTab _ ->
            Shell.Restore

        Camera (Viewport.Move _) ->
            Shell.Replace

        _ ->
            Shell.Push


update : Msg -> Model -> ( Model, Cmd Msg )
update msg m =
    let
        done n =
            ( n, Cmd.none )

        showSide dial =
            let
                v =
                    m.viewport

                crown =
                    v.crown

                camera =
                    Viewport.side dial v

                layers =
                    Layers.navigate (activeTab m) (Navigation.face dial) m.layers

                side =
                    if layers.selection == "stem" || layers.selection == "calendar" then
                        { camera | turnover = v.turnover }

                    else
                        { camera | crown = { crown | cover = Crown.Dial } }
            in
            done { m | inspection = Assembly Watch, dial = dial, layers = layers, sidebar = False, viewport = side }

        select id =
            let
                v =
                    m.viewport

                crown =
                    v.crown

                layers =
                    Layers.select (List.map .id (orderedParts m)) id m.layers

                k =
                    layers.selection

                adjusted =
                    { v
                        | fittingRotor = v.fittingRotor && k == "rotor"
                        , turnover = Nothing
                        , crown =
                            { crown
                                | cover =
                                    if k == "stem" && not (exploded m) then
                                        Crown.Bare

                                    else if k == "calendar" then
                                        Crown.Discs

                                    else
                                        Crown.Dial
                            }
                    }
            in
            if layers == m.layers && id /= Layers.all then
                done m

            else
                done { m | layers = layers, viewport = adjusted }
    in
    case msg of
        Select k ->
            select k

        -- The winding works live on the back, so show that side first.
        ShowPower k ->
            if List.any (\part -> part.id == k) (orderedParts m) then
                update (Select k) m

            else
                let
                    ( back, _ ) =
                        showSide False
                in
                update (Select k) { back | layers = Layers.initial }

        Toggle k ->
            let
                v =
                    m.viewport
            in
            done
                { m
                    | viewport =
                        { v
                            | turnover =
                                if k == "stem" then
                                    Nothing

                                else
                                    v.turnover
                            , fittingRotor = v.fittingRotor && k /= "rotor"
                        }
                    , layers = Layers.toggle k m.layers
                }

        Isolate ->
            done { m | layers = Layers.isolate layerIds m.layers }

        ToggleSound ->
            done { m | sound = Sound.toggle m.sound }

        Play ->
            if m.physics.stalled && not (isMesh m) then
                case m.inspection of
                    Regulator _ ->
                        update (Study Bench.Nudge) m

                    _ ->
                        done { m | physics = Dynamics.nudge m.physics, playing = True }

            else
                done { m | playing = not m.playing }

        Speed v ->
            done { m | speed = v }

        Go Navigation.Meshing ->
            case m.inspection of
                Teeth _ ->
                    done m

                _ ->
                    done { m | inspection = Teeth (Mesh.initial m.profile), sidebar = False }

        Go Navigation.Escapement ->
            case m.inspection of
                Regulator state ->
                    done { m | viewport = Bench.camera state m.viewport }

                _ ->
                    let
                        state =
                            Bench.initial m.physics
                    in
                    done { m | inspection = Regulator state, viewport = Bench.enter state m.viewport, playing = not state.physics.stalled, sidebar = False }

        Go Navigation.Overlay ->
            case m.inspection of
                Overlays _ ->
                    done m

                _ ->
                    done { m | inspection = Overlays (Overlay.initial References.scene References.assembled), sidebar = False }

        OverlayMsg event ->
            case m.inspection of
                Overlays state ->
                    done { m | inspection = Overlays (Overlay.update References.scene event state), sidebar = False }

                _ ->
                    done m

        Go Navigation.CadPart ->
            update (Go Navigation.Cad) m

        Go Navigation.Cad ->
            case m.inspection of
                CadView _ ->
                    done m

                _ ->
                    done { m | inspection = CadView CadInspection.initial, sidebar = False }

        CadMsg event ->
            case m.inspection of
                CadView state ->
                    case event of
                        CadInspection.Operate action ->
                            update (Camera (Viewport.CrownAction action)) m

                        CadInspection.OpenManual step ->
                            update (Pdf (Manual.Open (Catalogue.page step))) m

                        _ ->
                            done { m | inspection = CadView (CadInspection.update event state) }

                _ ->
                    done m

        Study event ->
            case m.inspection of
                Regulator state ->
                    let
                        updated =
                            Bench.update event state

                        next =
                            setBench updated m
                    in
                    case event of
                        Bench.FocusOn _ ->
                            done { next | viewport = Bench.enter updated m.viewport, sidebar = False }

                        Bench.Nudge ->
                            done { next | playing = True }

                        Bench.Scrub _ ->
                            done { next | playing = False }

                        Bench.Jump _ ->
                            done { next | playing = False }

                        _ ->
                            done next

                _ ->
                    done m

        Lens event ->
            case m.inspection of
                Teeth mesh ->
                    let
                        next =
                            { m | inspection = Teeth (Mesh.update event mesh) }
                    in
                    case event of
                        Meshing.Scrub _ ->
                            done { next | playing = False }

                        Meshing.Choose _ ->
                            done { next | sidebar = False }

                        _ ->
                            done next

                _ ->
                    done m

        RestoreTab destination ->
            update (Go destination) m

        Go Navigation.Dial ->
            showSide True

        Go Navigation.Back ->
            showSide False

        Go (Navigation.Exploded Exhibit.Tray) ->
            update (Build (Exploded.Choose Exploded.Tray)) { m | inspection = Assembly Construction, layers = Layers.initial }

        Go (Navigation.Exploded Exhibit.Sequence) ->
            let
                mode =
                    Exploded.start m.viewport.exhibit.mode
            in
            update (Build (Exploded.Choose mode)) { m | inspection = Assembly Construction, layers = Layers.initial }

        Build event ->
            let
                v =
                    m.viewport

                updated =
                    Exploded.update event v.exhibit

                camera =
                    { v | exhibit = updated }
            in
            case event of
                Exploded.Source n ->
                    update (Pdf (Manual.Open n)) m

                Exploded.Choose mode ->
                    let
                        manual =
                            case Exploded.reference mode of
                                0 ->
                                    m.manual

                                n ->
                                    Manual.follow n m.manual
                    in
                    done { m | manual = manual, viewport = Viewport.reset True camera, sidebar = False }

                _ ->
                    done { m | viewport = camera }

        Go (Navigation.Exploded Exhibit.Stack) ->
            let
                v =
                    m.viewport
            in
            done { m | inspection = Assembly Construction, layers = Layers.initial, viewport = Viewport.reset True { v | exhibit = Exploded.initial } }

        Camera action ->
            let
                ( viewport, pick ) =
                    Viewport.update (elapsed m) action (exploded m) m.layers.selection m.viewport

                beforeRank =
                    Crown.detentIndex m.viewport.crown.position

                afterRank =
                    Crown.detentIndex viewport.crown.position

                soundWithClick =
                    if afterRank > beforeRank then
                        Acoustics.crownClick 6 m.sound

                    else if afterRank < beforeRank then
                        Acoustics.crownClick 7 m.sound

                    else if viewport.crown.days /= m.viewport.crown.days || viewport.crown.dates /= m.viewport.crown.dates then
                        Acoustics.crownClick 8 m.sound

                    else
                        m.sound

                face =
                    case viewport.aim of
                        Just goal ->
                            cos goal.x * cos goal.y < 0

                        Nothing ->
                            Navigation.dialSide m.dial viewport

                next =
                    if action == Viewport.FitRotor then
                        let
                            layers =
                                m.layers
                        in
                        { m | viewport = viewport, dial = face, layers = { layers | peeled = [], hidden = List.filter (\id -> not (List.member id [ "bridges", "balance", "stem", "rotor" ])) layers.hidden } }

                    else
                        withViewport viewport { m | sound = soundWithClick, dial = face }
            in
            case m.inspection of
                Regulator state ->
                    case Bench.pluck action m.viewport m.playing state of
                        Just ( held, playing ) ->
                            done (setBench held { m | playing = playing })

                        Nothing ->
                            case ( action, pick ) of
                                ( Viewport.Home, _ ) ->
                                    done { m | viewport = Bench.camera state m.viewport }

                                ( _, Just k ) ->
                                    update (Study (Bench.pick k)) next

                                _ ->
                                    done next

                _ ->
                    case pick of
                        Just k ->
                            if exploded m then
                                case String.toInt k of
                                    Just n ->
                                        update (Build (Exploded.Choose (Exploded.select viewport.exhibit.mode n))) next

                                    Nothing ->
                                        done next

                            else
                                update (Select k) next

                        Nothing ->
                            done next

        Reserve value ->
            done { m | physics = Dynamics.wind (Maybe.withDefault 0 (String.toFloat value) - m.physics.reserve) m.physics }

        Beat ->
            case m.inspection of
                Teeth mesh ->
                    done { m | playing = False, inspection = Teeth (Meshing.next mesh) }

                Regulator state ->
                    done (setBench (Bench.next state) { m | playing = False })

                _ ->
                    done { m | playing = False, physics = Dynamics.step m.profile.rate m.physics }

        Clock zone now ->
            done (sync { m | zone = zone, now = now })

        Refresh ->
            ( m, refresh )

        Sync ->
            let
                v =
                    m.viewport
            in
            ( { m | speed = 1, playing = not m.physics.stalled, viewport = { v | crown = Crown.initial } }, refresh )

        Frame stamp ->
            done (Simulation.frame stamp m)

        Pdf (Manual.Inspect k) ->
            update (Build (Exploded.Choose (Exploded.select m.viewport.exhibit.mode k))) { m | inspection = Assembly Construction, layers = Layers.initial, sidebar = False }

        Pdf action ->
            done { m | manual = Manual.update action m.manual }

        Escape ->
            if Manual.isOpen m.manual then
                update (Pdf Manual.Close) m

            else
                done { m | focus = False, sidebar = False }

        Sidebar ->
            done (Shell.sidebar m)

        Focus ->
            done (Shell.focus m)


shortcut m key =
    case key of
        Shell.Escape ->
            Just Escape

        Shell.Move by ->
            if Manual.isOpen m.manual && not (Manual.pinned m.manual) then
                Nothing

            else
                sequence m |> Maybe.andThen (\step -> Plan.at (step.ordinal + by) Disassembly.plan) |> Maybe.map (Exploded.Sequence >> Exploded.Choose >> Build)


subscriptions m =
    Sub.batch
        [ Shell.clock (wantsFrames m) Frame Refresh
        , case m.inspection of
            CadView st ->
                Sub.batch
                    [ if st.cyclePlaying then
                        Time.every 650 (\_ -> CadMsg CadInspection.StepCycle)

                      else
                        Sub.none
                    , if m.playing && m.speed == 1 && not (wantsFrames m) then
                        Time.every 1000 (\_ -> Refresh)

                      else
                        Sub.none
                    ]

            _ ->
                Sub.none
        ]


main : Program String Model Msg
main =
    Shell.application
        { capabilities = Navigation.capabilities Navigation.Dial [ Navigation.Back, Navigation.Exploded Exhibit.Stack, Navigation.Escapement, Navigation.Meshing, Navigation.Overlay, Navigation.Cad ]
        , slug = identity
        , init = \destination _ -> ( update (RestoreTab destination) (init Profile.reference) |> Tuple.first, refresh )
        , view = Presentation.view
        , update = Shell.timed wantsFrames update
        , page = activeTab
        , restore = RestoreTab
        , history = history
        , shortcut = shortcut
        , subscriptions = subscriptions
        }
