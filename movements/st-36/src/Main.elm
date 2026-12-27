module Main exposing (main)

import Acoustics
import Balance
import Bench
import Crown
import Disassembly
import Mainspring
import Mesh
import Presentation
import Profile
import References
import Runtime exposing (camera, draw, frame, orbitView, send)
import Session exposing (Flags, Model, Msg(..), groupIds, groups, isolated, layerIds, limits)
import Simulation exposing (animating, elapsed, running, sync)
import Studio.Exploded as Exploded
import Studio.Inspection as Inspection
import Studio.Layers as Layers
import Studio.Meshing as Meshing
import Studio.Navigation as Navigation
import Studio.Overlay as Overlay
import Studio.Shell as Shell
import Task
import Time
import Watch.Acoustics as Sound
import Watch.Disassembly as Plan
import Workspace exposing (assembly, detail, operable)


main : Program Flags Model Msg
main =
    Shell.application
        { capabilities = Navigation.capabilities Navigation.Dial [ Navigation.Back, Navigation.Exploded Exploded.Stack, Navigation.Escapement, Navigation.Meshing, Navigation.Overlay, Navigation.Cad ]
        , slug = .tab
        , init = \destination flags -> ( Session.init destination flags, refresh )
        , update = Shell.timed animating update
        , page = .state >> .page
        , restore = Navigate
        , history = history
        , shortcut =
            \m key ->
                if key == Shell.Escape || not m.notes then
                    Just (Key key)

                else
                    Nothing
        , view = Presentation.view
        , subscriptions = Runtime.subscriptions
        }


history msg =
    case msg of
        Navigate _ ->
            Shell.Restore

        Orbit _ ->
            Shell.Replace

        _ ->
            Shell.Push


refresh =
    Task.perform identity (Task.map2 Clock Time.here Time.now)


update : Msg -> Model -> ( Model, Cmd Msg )
update msg m =
    let
        s =
            m.state

        change next =
            send { m | state = next, hover = 0, sidebar = False }

        moveStep delta =
            let
                current =
                    Disassembly.at s.step m.steps
            in
            case Plan.at (current.ordinal + delta) m.steps of
                Just target ->
                    inspect target.first.number

                Nothing ->
                    ( m, Cmd.none )

        inspect n =
            change
                { s
                    | step =
                        if Navigation.inspection s.page then
                            clamp 1 (List.length m.parts) n

                        else
                            (Disassembly.at n m.steps).first.number
                    , area = ""
                    , control = Inspection.Section
                    , section = Inspection.Off
                    , cadPage =
                        if s.cadPage == Inspection.Tolerances then
                            Inspection.Parts

                        else
                            s.cadPage
                    , ghost = False
                    , page =
                        if Navigation.inspection s.page then
                            Navigation.CadPart

                        else
                            Navigation.Exploded Exploded.Sequence
                    , reverse = False
                    , layers = Layers.initial
                }

        advance now dt seconds =
            let
                next =
                    Simulation.advance now dt seconds m
            in
            ( next, frame next )

        show group =
            send { m | state = { s | layers = Layers.select (groupIds s.page) group s.layers, reverse = False } }
    in
    case msg of
        Tab t ->
            update (Navigate t) m

        Orbit angles ->
            let
                side =
                    Navigation.face (Navigation.dialSide (s.page == Navigation.Dial) angles)
            in
            if not (assembly s) || side == s.page then
                ( m, Cmd.none )

            else
                let
                    next =
                        { s | page = side }
                in
                ( { m | state = next }
                , orbitView { m | state = next }
                )

        Navigate key ->
            let
                start =
                    Workspace.initial key

                bench =
                    m.bench

                studyState =
                    if start.page == Navigation.Escapement && s.page /= start.page then
                        { bench | playing = True }

                    else
                        bench

                next =
                    { start
                        | step =
                            if start.page == Navigation.Exploded Exploded.Sequence then
                                (Disassembly.at s.step m.steps).first.number

                            else
                                s.step
                        , layers = Layers.navigate s.page start.page s.layers
                        , metal = s.metal
                        , spread =
                            if Navigation.construction start.page then
                                m.stackSpread

                            else
                                start.spread
                    }
            in
            send { m | state = next, bench = studyState, crown = Tuple.first (Crown.update m.reserve (Crown.Release False) (Crown.settle m.crown)), overlay = Overlay.initial identity References.assembled, notes = False, sidebar = False, hover = 0 }

        Lens action ->
            let
                next =
                    Mesh.update action m.mesh

                changed =
                    { m | mesh = next, sidebar = m.sidebar && next.study == m.mesh.study }
            in
            ( changed, draw changed )

        Clock zone now ->
            send (sync now { m | zone = zone })

        Refresh ->
            ( m, refresh )

        Sync ->
            let
                crown =
                    m.crown
            in
            ( { m | playing = True, speed = 1, crown = { crown | offset = 0, pending = 0, linked = True } }, refresh )

        Tick now ->
            let
                dt =
                    Shell.deltaMs m.lastFrame now

                stamped =
                    { m | lastFrame = Just now }
            in
            if s.page == Navigation.Meshing then
                update (Lens (Meshing.Tick (dt * m.speed / 1000))) stamped

            else if s.page == Navigation.Escapement then
                update (Study (Bench.Tick dt)) stamped

            else
                advance (Just now)
                    dt
                    (if running m then
                        dt * 0.001 * m.speed

                     else
                        0
                    )

        Study action ->
            let
                bench =
                    Bench.update action m.bench

                sound =
                    case action of
                        Bench.Tick dt ->
                            Acoustics.study (Basics.min 100 dt / 1000) m.bench bench m.sound

                        _ ->
                            m.sound

                next =
                    { m | bench = bench, sound = sound }
            in
            if bench.lens /= m.bench.lens || bench.labels /= m.bench.labels then
                send { next | sidebar = bench.lens == m.bench.lens && m.sidebar }

            else
                ( next, frame next )

        CrownAction action ->
            if operable s then
                let
                    ( crown, reserve ) =
                        Crown.update m.reserve action (Crown.align (elapsed m) m.crown)

                    next =
                        { m
                            | crown = crown
                            , reserve = reserve
                            , lastFrame =
                                if animating m then
                                    m.lastFrame

                                else
                                    Nothing
                        }
                in
                if Navigation.inspection s.page && s.control /= Inspection.Crown then
                    send { next | state = { s | control = Inspection.Crown } }

                else
                    ( next, frame next )

            else
                ( m, Cmd.none )

        ShowPower ->
            let
                ( back, _ ) =
                    update (Navigate Navigation.Back) { m | state = { s | layers = Layers.initial } }

                ( selectedModel, cmd ) =
                    update (Select "Barrel") back
            in
            ( { selectedModel | focus = False }
            , cmd
            )

        Reserve raw ->
            update (Wind (String.toFloat raw |> Maybe.withDefault m.reserve)) m

        ToggleSound ->
            ( { m | sound = Sound.toggle m.sound }, Cmd.none )

        Wind value_ ->
            let
                next =
                    { m
                        | reserve = clamp 0 Mainspring.capacity value_
                        , crown =
                            if value_ <= 0 then
                                Crown.unlink (Crown.settle m.crown)

                            else
                                Crown.settle m.crown
                    }
            in
            ( next, frame next )

        Play ->
            if s.page == Navigation.Meshing then
                update (Lens Meshing.Play) m

            else if s.page == Navigation.Escapement then
                update (Study Bench.Play) m

            else if not (Balance.moving m.reserve m.balance) then
                update ShowPower m

            else
                ( { m | playing = not m.playing }, Cmd.none )

        Step ->
            advance Nothing 0 (1 / Profile.beatsPerSecond) |> Tuple.mapFirst (\x -> { x | playing = False })

        Speed speed ->
            ( { m | speed = speed }, Cmd.none )

        StepFound found ->
            ( { m | hasStep = found }, Cmd.none )

        CadResult result ->
            ( { m | kernel = result }, Cmd.none )

        CadAction action ->
            ( m, Runtime.command action m )

        CadPage page ->
            if page == Inspection.Tolerances || s.cadPage == Inspection.Tolerances then
                send { m | state = { s | cadPage = page, page = Navigation.Cad, section = Inspection.Off, area = "", spread = 0, ghost = page == Inspection.Tolerances, control = Inspection.Section, shift = 0 } }

            else
                send { m | state = { s | cadPage = page } }

        Ghost ->
            change { s | ghost = not s.ghost }

        Probe id ->
            send { m | state = { s | probe = id, shift = 0 } }

        Shift offset ->
            send { m | state = { s | shift = offset } }

        Area key ->
            change
                { s
                    | area = key
                    , page = Navigation.Cad
                    , section = Inspection.Off
                    , spread = 0
                    , ghost = False
                    , control = Inspection.Section
                    , cadPage =
                        if s.cadPage == Inspection.Tolerances then
                            Inspection.Overview

                        else
                            s.cadPage
                }

        Control name ->
            if name == Inspection.Section then
                change { s | control = name }

            else
                change
                    { s
                        | control = name
                        , page = Navigation.Cad
                        , spread = 0
                        , section = Inspection.Off
                        , area =
                            if name == Inspection.Cycle then
                                "escape"

                            else
                                ""
                        , ghost = False
                    }

        Cycle index ->
            change { s | cycle = index }

        Section axis ->
            let
                ( lo, hi ) =
                    limits m axis
            in
            change { s | section = axis, cut = (lo + hi) / 2, spread = 0 }

        Cut v ->
            change { s | cut = v }

        Inspect n ->
            if assembly s then
                case List.drop (n - 1) m.parts |> List.head of
                    Nothing ->
                        ( m, Cmd.none )

                    Just p ->
                        if List.any (\( g, _, _ ) -> g == p.layer) (groups s.page) then
                            show p.layer

                        else
                            ( m, Cmd.none )

            else if List.member s.page [ Navigation.Escapement, Navigation.Meshing ] then
                ( m, Cmd.none )

            else
                inspect n

        Over n ->
            ( { m | hover = n }, Cmd.none )

        Mode v ->
            if v == Exploded.Sequence then
                update (Tab (Navigation.Exploded Exploded.Sequence)) m

            else
                change { s | page = Navigation.Exploded v, reverse = False, layers = Layers.initial }

        FullMovement ->
            change { s | page = Navigation.Cad, reverse = False, layers = Layers.initial }

        Select group ->
            show group

        Isolate ->
            change { s | layers = Layers.isolate layerIds s.layers, reverse = False }

        Hide group ->
            send { m | state = { s | layers = Layers.toggle group s.layers, reverse = False } }

        Spread v ->
            send
                { m
                    | state = { s | spread = v }
                    , stackSpread =
                        if s.page == Navigation.Exploded Exploded.Stack then
                            v

                        else
                            m.stackSpread
                }

        Finish v ->
            change { s | metal = v }

        OverlayMsg action ->
            let
                next =
                    { m | overlay = Overlay.update identity action m.overlay, sidebar = False }
            in
            ( next, draw next )

        Flip ->
            if assembly s && not (isolated s && List.member s.layers.selection [ "Barrel", "Balance" ]) then
                update
                    (Tab (Navigation.face (s.page == Navigation.Back)))
                    m

            else
                change { s | reverse = not s.reverse }

        Cam scale ->
            ( m, camera scale )

        Sidebar ->
            ( Shell.sidebar m, Cmd.none )

        Notes ->
            ( { m | notes = not m.notes }, Cmd.none )

        Focus ->
            ( Shell.focus m, Cmd.none )

        Key k ->
            case k of
                Shell.Escape ->
                    if m.notes then
                        update Notes m

                    else if m.sidebar then
                        update Sidebar m

                    else if m.focus then
                        update Focus m

                    else
                        update (Tab (Navigation.parent s.page)) m

                Shell.Move by ->
                    if s.page == Navigation.Escapement && by > 0 then
                        update (Study Bench.Next) m

                    else if s.page == Navigation.Exploded Exploded.Sequence then
                        moveStep by

                    else if Navigation.construction s.page || detail s then
                        inspect (s.step + by)

                    else
                        ( m, Cmd.none )
