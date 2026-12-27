module Presentation exposing (view)

import Bench
import CalendarStudy
import Catalogue
import Crown
import Disassembly
import Dynamics
import Exploded
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events
import Html.Lazy exposing (lazy, lazy4)
import Inspection as CadInspection
import Json.Decode as D
import Mainspring
import Manual
import Mesh
import References
import Session exposing (Inspection(..), Model, Msg(..), elapsed, exploded, guided, isBench, isMesh, isOverlay, isolated, live, orderedParts, sequence, tray)
import Studio.Crown as Controls
import Studio.Disassembly as Guide
import Studio.Format exposing (two)
import Studio.Layers as Layers
import Studio.Meshing as Meshing
import Studio.Overlay as Overlay
import Studio.Power as Power
import Studio.Shell as Shell
import Studio.Transport as Transport
import Studio.Ui as Ui exposing (btn, hints, icon, spec)
import Viewport
import Wordmark


powerPanel m =
    let
        reserve =
            m.physics.reserve

        capacity =
            Dynamics.capacity
    in
    Power.panel reserve
        capacity
        (Mainspring.compute Mainspring.seiko7009 reserve)
        { adjust = Reserve
        , charging =
            if reserve >= capacity * 0.995 then
                "Bridle slipping"

            else
                "Magic Lever"
        , details = [ spec "SPRON 100" "0.95×0.115×380 mm" ]
        , actions =
            [ btn "" (Camera (Viewport.Spin 15)) "Spin rotor counterclockwise" [ icon "RotateCcw", text "Spin" ]
            , if m.layers.selection == "rotor" && not (exploded m) then
                btn
                    (if m.viewport.fittingRotor then
                        "chosen"

                     else
                        ""
                    )
                    (Camera Viewport.FitRotor)
                    "Rotor fitting position · guide p. 5"
                    [ text
                        (if m.viewport.fittingRotor then
                            "Release"

                         else
                            "Align"
                        )
                    ]

              else
                text ""
            , btn "clockwise" (Camera (Viewport.Spin -15)) "Spin rotor clockwise" [ text "Spin", icon "RotateCcw" ]
            ]
        , notes = []
        }


reserveButton m =
    Power.button m.physics.reserve Dynamics.capacity (ShowPower "rotor")


crownFeedback m =
    let
        crown =
            m.viewport.crown

        face =
            Crown.readout (elapsed m) crown
    in
    Controls.feedback
        (if exploded m || guided m || crown.blocked > 0 then
            Nothing

         else if crown.position == Crown.Time then
            Just ("Set time · " ++ two face.hour ++ ":" ++ two face.minute)

         else if crown.position == Crown.Date then
            Just ("Quickset · " ++ Crown.dayName face.star ++ " " ++ two (1 + modBy 31 face.date))

         else if crown.pressed > 0 || crown.snap > 0 then
            Just ("Day · " ++ Crown.dayName face.star)

         else
            Nothing
        )



-- On the dial-side works, the chosen lens decides which peeled layers
-- come back.


studyPeel m =
    let
        cover =
            m.viewport.turnover
                |> Maybe.map .cover
                |> Maybe.withDefault m.viewport.crown.cover
    in
    if m.layers.selection /= "stem" then
        m.layers.peeled

    else
        case cover of
            Crown.Dial ->
                []

            Crown.Discs ->
                List.filter (\k -> k /= "calendar") m.layers.peeled

            _ ->
                m.layers.peeled


masthead p =
    Ui.masthead
        [ h1 [ attribute "aria-label" p.name ] [ Wordmark.view, text "7009A" ]
        , Ui.facts "Automatic" p
        ]


panel m =
    let
        description a =
            if a.id == "stem" && m.viewport.turnover /= Nothing then
                if Maybe.map .cover m.viewport.turnover == Just Crown.Driver then
                    "Follow the pin and finger around the fixed screw. The lower finger advances the date ring."

                else
                    "Scrub Sunday 31 to Monday 1. The two day-star steps are timed approximately."

            else if a.id == "stem" && m.viewport.crown.cover == Crown.Bare then
                "Watch the yoke shift the clutch. At the second click, the fine face teeth meet the minute wheel."

            else if a.id == "stem" then
                "Press for day, pull once for date, twice for time. Seconds keep running."

            else
                a.detail

        content a =
            if List.member a.id [ "rotor", "barrel" ] then
                powerPanel m

            else if a.id == "calendar" then
                label [ class "wheel-opacity" ]
                    [ span [] [ text "Wheel opacity" ]
                    , span [] [ text (String.fromInt m.viewport.discOpacity ++ "%") ]
                    , input [ type_ "range", Html.Attributes.min "0", Html.Attributes.max "100", value (String.fromInt m.viewport.discOpacity), attribute "aria-label" "Wheel opacity", title "Fade the day and date discs to see the mechanism", Html.Events.onInput (Camera << Viewport.DiscOpacity) ] []
                    ]

            else if a.id == "stem" then
                case m.viewport.turnover of
                    Just study ->
                        Html.map (Camera << Viewport.Turnover) (CalendarStudy.panel study)

                    Nothing ->
                        div []
                            [ Html.map (Camera << Viewport.CrownAction) (Crown.keylessPanel (elapsed m) m.viewport.crown)
                            , div [ class "actions" ] [ btn "outline" (Camera (Viewport.Turnover (Just CalendarStudy.initial))) "Midnight study" [ icon "Clock3", text "Midnight study" ] ]
                            ]

            else
                text ""
    in
    Layers.panel
        { dial = m.dial
        , parts = orderedParts m
        , state = m.layers
        , select = Select
        , hide = Toggle
        , isolate = Isolate
        , isolated = isolated m
        , opens = \a -> a.id == "barrel"
        , more = \a -> btn "outline" (Pdf (Manual.Open a.page)) "View source" [ icon "BookOpen", text "Manual" ]
        , description = description
        , content = content
        , caption = "CROWN · SET TIME & DATE"
        , crown = Html.map (Camera << Viewport.CrownAction) (Crown.panel (elapsed m) m.viewport.crown)
        }


transport m =
    let
        mode =
            case m.inspection of
                Teeth mesh ->
                    Transport.Meshing (Html.map Lens (Meshing.scrubber mesh))

                Regulator state ->
                    Transport.Escapement (Html.map Study (Bench.scrubber state))

                _ ->
                    Transport.Movement m.profile.rate (Dynamics.number m.physics)
    in
    Transport.view
        { playing = m.playing
        , play = Play
        , step = Beat
        , speed = m.speed
        , setSpeed = Speed
        , sound = m.sound.enabled
        , toggleSound = ToggleSound
        , restart =
            if m.physics.stalled && not (isMesh m) then
                Just "Nudge balance"

            else
                Nothing
        }
        mode


guideStep m =
    if exploded m then
        Exploded.reference m.viewport.exhibit.mode

    else
        0


view : Model -> Shell.Screen Msg
view m =
    { select = Go
    , playing = m.playing
    , comparing = Manual.pinned m.manual
    , header =
        { masthead = masthead m.profile
        , sidebar = Sidebar
        , notes = Pdf Manual.Notes
        , manual =
            Just
                { open = Manual.pinned m.manual
                , toggle =
                    if Manual.pinned m.manual then
                        Pdf Manual.Close

                    else
                        Pdf (Manual.Open (Catalogue.page (guideStep m)))
                }
        , repository = Just "https://github.com/Arkham/movement-studio/tree/main/movements/seiko-7009"
        }
    , panel = sidePanel m
    , stage = stage m
    , hud =
        [ case m.inspection of
            Regulator state ->
                Bench.overlay m.profile m.viewport state

            Overlays _ ->
                text ""

            CadView _ ->
                text ""

            Assembly _ ->
                if guided m then
                    div [ class "sequence-space" ] [ div [ class "comparison-labels" ] Guide.labels ]

                else if not (exploded m) && m.viewport.crown.blocked > 0 then
                    div [ class "quickset-warning", attribute "role" "status" ] [ text "Quickset locked 21:00–04:00. Pull to the second click and move the hands outside this window." ]

                else
                    crownFeedback m

            Teeth mesh ->
                Mesh.overlay m.viewport mesh
        , Transport.status (Just Sync)
            Play
            (if m.physics.stalled && not (isMesh m) then
                Transport.Stopped

             else if not m.playing then
                Transport.Paused

             else if isMesh m || isBench m then
                Transport.Running

             else
                Transport.Clock (m.speed == 1 && not (Crown.adjusted m.viewport.crown))
            )
        , if isBench m || isMesh m || isOverlay m || exploded m then
            text ""

          else
            reserveButton m
        ]
    , picker = mobilePicker m
    , tools = tools m
    , dock = dock m
    , extras = [ Transport.output m.sound, Html.map Pdf (Manual.view (guideStep m) m.manual) ]
    }


sidePanel m =
    case m.inspection of
        Teeth mesh ->
            Html.map Lens (Mesh.panel m.profile mesh)

        Regulator state ->
            Html.map Study (Bench.panel m.profile state)

        Overlays state ->
            Html.map OverlayMsg (Overlay.panel References.pairs state)

        CadView state ->
            Html.map CadMsg (lazy CadInspection.panel state)

        Assembly _ ->
            if exploded m then
                Html.map Build (lazy Exploded.view m.viewport.exhibit)

            else
                panel m


stage m =
    case m.inspection of
        Regulator state ->
            Html.map Camera (Bench.stage m.viewport state)

        Overlays state ->
            References.stage state

        CadView state ->
            Html.map CadMsg (lazy4 CadInspection.stage (elapsed m) (m.physics.reserve / Dynamics.capacity) m.viewport.crown state)

        Assembly _ ->
            div [ class "watch-space" ]
                [ Html.map Camera (Viewport.view m.profile m.physics m.layers.selection (m.layers.hidden ++ studyPeel m) (m.layers.selection == "barrel" && isolated m) (exploded m) m.viewport)
                , div [ id "labels" ]
                    (if tray m then
                        List.map (Html.map Build) Exploded.badges

                     else
                        []
                    )
                ]

        Teeth mesh ->
            node "watch-stage" (Html.Events.on "viewport" (D.field "detail" (D.map2 (\w h -> Camera (Viewport.Resize w h)) (D.field "width" D.float) (D.field "height" D.float))) :: List.map (Html.Attributes.map Lens) (Mesh.stage m.viewport mesh)) []


mobilePicker m =
    case m.inspection of
        Overlays state ->
            Html.map OverlayMsg (Overlay.picker References.pairs state)

        CadView state ->
            Html.map CadMsg (CadInspection.picker state)

        Teeth mesh ->
            Html.map Lens (Mesh.picker m.profile mesh)

        _ ->
            text ""


tools m =
    case m.inspection of
        Overlays _ ->
            text ""

        CadView state ->
            Ui.inspectionTools m.focus Focus (CadMsg << CadInspection.Zoom) state.transparent (CadMsg CadInspection.ToggleTransparent) (CadMsg CadInspection.ResetView)

        Teeth mesh ->
            Meshing.tools m.focus Focus Lens mesh

        _ ->
            if tray m then
                text ""

            else
                Ui.orbitTools m.focus Focus (Camera << Viewport.Zoom) m.dial (Camera Viewport.Flip) (Camera Viewport.Home)


dock m =
    case m.inspection of
        Overlays state ->
            Overlay.dock OverlayMsg state

        CadView state ->
            [ div [ class "paired" ] [ Html.map CadMsg (CadInspection.separation state), Html.map CadMsg (CadInspection.dock (elapsed m) m.viewport.crown state) ], hints "Drag to orbit" ]

        Teeth _ ->
            [ transport m, hints "Drag to turn gears" ]

        Regulator _ ->
            [ transport m
            , hints
                (if live m then
                    "Drag and release the balance rim"

                 else
                    "Drag to rotate"
                )
            ]

        Assembly _ ->
            let
                s =
                    m.viewport.exhibit

                controls items =
                    div [ class "paired" ] (items ++ [ Html.map Build (Exploded.switch s.mode) ])
            in
            case sequence m of
                Just step ->
                    [ controls (Guide.controls Disassembly.plan step ("Fig. " ++ String.fromInt step.first.number) (Catalogue.partNumber step.first) (Exploded.Sequence >> Exploded.Choose >> Build))
                    , hints "Drag to rotate"
                    ]

                Nothing ->
                    if tray m then
                        [ controls [], Html.map Build (Exploded.hint s) ]

                    else if exploded m then
                        [ controls [ Html.map Build (Exploded.controls s), transport m ], hints "Drag to rotate" ]

                    else
                        [ transport m, hints "Drag to rotate" ]
