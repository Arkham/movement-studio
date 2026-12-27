module Presentation exposing (view)

import Balance
import Bench
import Crown
import Disassembly
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Lazy exposing (lazy3, lazy5)
import Inspection as CadInspection
import Mainspring
import Mesh
import Profile
import References
import Session exposing (Model, Msg(..), dialWorks, groups, isolated, selectedPart)
import Simulation exposing (elapsed, running, wound)
import Studio.Crown as Controls
import Studio.Disassembly as Guide
import Studio.Exploded as Exploded
import Studio.Format as Format exposing (reserveTime, two)
import Studio.Inspection as Inspection
import Studio.Layers as Layers
import Studio.Meshing as Meshing
import Studio.Navigation as Navigation
import Studio.Overlay as Overlay
import Studio.Power as Power
import Studio.Shell as Shell
import Studio.Transport as Transport
import Studio.Ui as Ui exposing (btn, hints, icon, spec)
import Watch.Disassembly as Plan
import Workspace exposing (assembly, detail, operable, overlay, tray)


masthead =
    Ui.masthead
        [ h1 [ attribute "aria-label" Profile.reference.name ] [ span [ class "maker" ] [ text "SEA-GULL" ], span [ class "calibre" ] [ text "ST36" ] ]
        , Ui.facts "Manual wind" Profile.reference
        ]


numbers step =
    if Disassembly.kind step == Disassembly.Single then
        two (Disassembly.last step)

    else
        two step.first.number ++ "–" ++ two (Disassembly.last step)


powerPanel m =
    let
        reserve =
            wound m

        capacity =
            Mainspring.capacity
    in
    Power.panel reserve
        capacity
        (Mainspring.compute reserve)
        { adjust = Reserve
        , charging =
            if reserve >= capacity * 0.995 then
                "Full wind"

            else
                "Manual wind"
        , details = [ spec "Balance amplitude" (String.fromInt (round (m.balance.arc * 180 / pi)) ++ "°") ]
        , actions = [ btn "" (Wind 0) "Let down" [ text "Empty" ], btn "" (CrownAction Crown.WindArbor) "Wind one arbor turn" [ text "+1 turn" ], btn "" (Wind Mainspring.capacity) "Full wind" [ text "Full" ] ]
        , notes = [ span [ class "energy-note" ] [ text "46 h rated. Torque and energy are estimates from the model spring." ] ]
        }


reserveButton m =
    Power.button (wound m) Mainspring.capacity ShowPower


crownControls m showWorks =
    Html.map CrownAction (Crown.panel (elapsed m) (wound m) showWorks m.crown)


crownFeedback m =
    let
        setting =
            m.crown.position == Crown.Time
    in
    Controls.feedback
        (if operable m.state && (not (Navigation.inspection m.state.page) || m.state.control == Inspection.Crown) && (setting || m.crown.flash > 0) then
            Just
                (if setting then
                    "Set time · " ++ Crown.readout (elapsed m) m.crown

                 else if Mainspring.capacity - wound m < 1 then
                    "Fully wound"

                 else
                    "Wind · " ++ reserveTime (wound m)
                )

         else
            Nothing
        )


layers m =
    let
        s =
            m.state

        content part =
            if List.member part.id [ "Barrel", "Balance" ] then
                powerPanel m

            else if List.member part.id [ dialWorks, "Winding", "Hands" ] then
                crownControls m (part.id == dialWorks)

            else
                text ""
    in
    Layers.panel
        { dial = s.page == Navigation.Dial
        , parts = List.map (\( name, glyph, desc ) -> { id = name, name = name, icon = glyph, detail = desc }) (groups s.page)
        , state = s.layers
        , select = Select
        , hide = Hide
        , isolate = Isolate
        , isolated = isolated s
        , opens = \p -> p.id == "Barrel"
        , more = always (btn "outline" (Tab (Navigation.Exploded Exploded.Stack)) "Exploded view" [ icon "Layers", text "Exploded" ])
        , description = .detail
        , content = content
        , caption = "CROWN · WIND & SET TIME"
        , crown = crownControls m False
        }


explodedModes s =
    { active =
        case s.page of
            Navigation.Exploded mode ->
                mode

            _ ->
                Exploded.Stack
    , stack = Mode Exploded.Stack
    , tray = Mode Exploded.Tray
    , sequence = Mode Exploded.Sequence
    }


metrics p step =
    let
        titleRow =
            div [ class "caption selection" ] [ h2 [] [ text step.name ] ]

        qty =
            List.length (Plan.members step)

        contents =
            case Disassembly.kind step of
                Disassembly.Screws ->
                    [ spec "Quantity" (String.fromInt qty), spec "Finish" p.finish, spec "Volume each" (p.volume ++ " mm³"), spec "Each · mm" p.dimensions ]

                Disassembly.Single ->
                    [ spec "Finish" p.finish, spec "Solid entries" (String.fromInt p.solids), spec "Volume sum" (p.volume ++ " mm³"), spec "Envelope · mm" p.dimensions ]
    in
    div [ class "details" ] (titleRow :: contents)


panel m =
    let
        s =
            m.state
    in
    if overlay s then
        Html.map OverlayMsg (Overlay.panel References.pairs m.overlay)

    else if assembly s then
        layers m

    else if Navigation.inspection s.page then
        lazy5 inspectionPanel s m.parts m.kernel m.report m.hasStep

    else if s.page == Navigation.Meshing then
        Html.map Lens (Mesh.panel m.mesh)

    else if s.page == Navigation.Escapement then
        Html.map Study (Bench.panel m.bench)

    else
        lazy3 explodedPanel s m.parts m.steps


inspectionPanel state parts kernel report hasStep =
    CadInspection.panel { state = state, parts = parts, kernel = kernel, report = report, hasStep = hasStep }


explodedPanel s parts steps =
    let
        p =
            selectedPart { state = s, parts = parts }

        step =
            Disassembly.at s.step steps

        info =
            Exploded.study (numbers step ++ " · " ++ p.group)
                (case Disassembly.kind step of
                    Disassembly.Screws ->
                        "Remove these matching screws together. Each position is highlighted in the movement."

                    Disassembly.Single ->
                        if List.member p.id [ "upperHole", "lowerHole" ] then
                            "The pierced ruby stays pressed into its metal setting, the chaton. The two lift out together."

                        else if List.member p.id [ "upperCap", "lowerCap" ] then
                            "The domed face meets the lyre spring. The flat oil face rests on the chaton, which holds the pierced jewel."

                        else if p.id == "washer" then
                            "Only the thin sleeve lifts off. The threaded post stays on the barrel bridge."

                        else
                            "Compare the isolated part with its highlighted position. Earlier steps have been lifted away."
                )
    in
    Exploded.panel
        { modes = explodedModes s
        , steps = steps
        , current =
            if detail s then
                Just s.step

            else
                Nothing
        , reference = numbers
        , inspect = Inspect
        , metal = s.metal
        , finish = Finish
        }
        info
        (metrics p step)


dock m =
    let
        s =
            m.state

        switch =
            Exploded.switch (explodedModes s)

        separation =
            Exploded.separation s.spread Spread

        transport () =
            let
                bar step speed setSpeed restart =
                    Transport.view
                        { playing = running m
                        , play = Play
                        , step = step
                        , speed = speed
                        , setSpeed = setSpeed
                        , sound = m.sound.enabled
                        , toggleSound = ToggleSound
                        , restart = restart
                        }
            in
            case s.page of
                Navigation.Escapement ->
                    bar (Study Bench.Next) m.bench.speed (Study << Bench.Speed) Nothing (Transport.Escapement (Html.map Study (Bench.scrubber m.bench)))

                Navigation.Meshing ->
                    bar (Lens Meshing.Next) m.speed Speed Nothing (Transport.Meshing (Html.map Lens (Meshing.scrubber m.mesh)))

                _ ->
                    bar Step
                        m.speed
                        Speed
                        (if Balance.moving m.reserve m.balance then
                            Nothing

                         else
                            Just "Wind movement"
                        )
                        (Transport.Movement Profile.reference.rate m.balance.beats)

        controls () =
            if Navigation.inspection s.page then
                let
                    section =
                        CadInspection.dock m
                in
                if s.section == Inspection.Off && s.page /= Navigation.CadPart && s.cadPage /= Inspection.Tolerances && s.control /= Inspection.Crown then
                    [ separation, section ]

                else
                    [ section ]

            else if detail s then
                let
                    step =
                        Disassembly.at s.step m.steps
                in
                Guide.controls m.steps step (numbers step) Nothing (\target -> Inspect target.first.number) ++ [ switch ]

            else if tray s then
                [ switch ]

            else
                [ separation, transport (), switch ]
    in
    if overlay s then
        Overlay.dock OverlayMsg m.overlay

    else
        [ if assembly s || List.member s.page [ Navigation.Escapement, Navigation.Meshing ] then
            transport ()

          else
            div [ class "paired" ] (controls ())
        , if tray s then
            Exploded.hint m.hover m.parts

          else
            hints
                (if s.page == Navigation.Meshing then
                    "Drag to turn the teeth"

                 else
                    "Drag to rotate"
                )
        ]


inspectionPicker state parts kernel =
    CadInspection.picker { state = state, parts = parts, kernel = kernel }


mobilePicker m =
    let
        s =
            m.state
    in
    if overlay s then
        Html.map OverlayMsg (Overlay.picker References.pairs m.overlay)

    else if s.page == Navigation.Meshing then
        Html.map Lens (Mesh.picker m.mesh)

    else if s.page == Navigation.Escapement then
        Html.map Study (Bench.picker m.bench)

    else if Navigation.inspection s.page then
        lazy3 inspectionPicker s m.parts m.kernel

    else
        text ""


lineage =
    let
        source url label =
            a [ href url, target "_blank", rel "noopener noreferrer" ] [ text label ]
    in
    p [ class "desc" ]
        [ text "The split-bridge "
        , source "https://calibercorner.com/seagull-caliber-ty3600/" "Sea-Gull ST36"
        , text " shown here is described as a clone of the "
        , source "https://calibercorner.com/panerai-caliber-op-xi/" "Panerai OP XI"
        , text ". Panerai developed the OP XI by modifying the "
        , source "https://calibercorner.com/eta-unitas-caliber-6497-1-vs-6497-2/" "ETA 6497-2"
        , text ". The dial in this demo is heavily inspired by the legendary "
        , source "https://www.prestigetime.com/Panerai-Luminor-Marina-44mm-pam00111.html" "PAM 111"
        , text "."
        ]


view : Model -> Shell.Screen Msg
view m =
    let
        s =
            m.state
    in
    { select = Tab
    , playing = running m
    , comparing = False
    , header =
        { masthead = masthead
        , sidebar = Sidebar
        , notes = Notes
        , manual = Nothing
        , repository = Just "https://github.com/Arkham/movement-studio/tree/main/movements/st-36"
        }
    , panel = panel m
    , stage = Shell.packedStage s.page m.parts Over Inspect
    , hud =
        [ if s.page == Navigation.Meshing then
            Mesh.overlay m.mesh

          else
            text ""
        , if assembly s || List.member s.page [ Navigation.Meshing, Navigation.Escapement ] then
            Transport.status
                (if assembly s && m.reserve > 0 && not m.balance.held then
                    Just Sync

                 else
                    Nothing
                )
                Play
                (if assembly s && not (Balance.moving m.reserve m.balance) then
                    Transport.Stopped

                 else if not (running m) then
                    Transport.Paused

                 else if not (assembly s) then
                    Transport.Running

                 else if m.reserve == 0 then
                    Transport.Coasting

                 else if m.balance.arc < 0.95 * Balance.target m.reserve then
                    Transport.Starting

                 else
                    Transport.Clock (m.speed == 1 && m.crown.linked && abs m.crown.offset < 0.0001)
                )

          else
            text ""
        , if assembly s then
            reserveButton m

          else
            text ""
        , crownFeedback m
        , if s.page == Navigation.Escapement then
            div [ class "phase-badge" ]
                [ span []
                    [ text
                        (if m.bench.expanded then
                            "Lift study"

                         else if m.bench.measuring then
                            "Timegrapher"

                         else
                            Format.frequency Profile.reference.rate
                        )
                    ]
                , text (Bench.phaseName m.bench)
                ]

          else
            text ""
        , if s.page == Navigation.Escapement then
            Bench.scope m.bench

          else
            text ""
        ]
    , picker = mobilePicker m
    , tools = stageTools m s
    , dock = dock m
    , extras =
        [ Transport.output m.sound
        , if m.notes then
            Ui.notes "SEA-GULL · ST36" Notes [ spec "Body / flange" "36.6 / 37.2 mm", spec "Small seconds at nine" "10.25 mm", spec "Frequency" (Format.rate Profile.reference.rate), spec "Numbered entries" (String.fromInt (List.length m.parts)), lineage, p [ class "desc" ] [ text "Kinematic CAD reconstruction. Steps assume a fully unwound, uncased movement. Geometry and removal order are illustrative, not service instructions. Sounds are synthesized from escapement, winding and crown events." ], p [ class "desc" ] [ text "The drawing sets the external diameters and hand fittings. Bridge outlines and the depth of each wheel and recess are estimates. Use Overlay to compare the reference views." ] ]

          else
            text ""
        ]
    }


stageTools m s =
    if overlay s || tray s then
        text ""

    else if s.page == Navigation.Meshing then
        Meshing.tools m.focus Focus Lens m.mesh

    else if Navigation.inspection s.page then
        Ui.inspectionTools m.focus Focus Cam s.ghost Ghost (Cam 0)

    else
        Ui.orbitTools m.focus Focus Cam s.reverse Flip (Cam 0)
