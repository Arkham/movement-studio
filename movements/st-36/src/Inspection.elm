module Inspection exposing (dock, panel, picker)

import Crown
import Html exposing (..)
import Html.Attributes exposing (..)
import Html.Events exposing (onClick, onInput)
import Lever
import Session exposing (Job(..), Msg(..), extent, limits, selectedPart)
import Simulation exposing (elapsed)
import Studio.Format exposing (fixed, two)
import Studio.Inspection as Inspection
import Studio.Navigation as Navigation
import Studio.Picker as Picker
import Studio.Ui as Ui exposing (icon, spec, tool)


pairName parts key =
    let
        name id =
            List.filter (\p -> p.id == id) parts |> List.head |> Maybe.map .name |> Maybe.withDefault id
    in
    String.split "+" key |> List.map name |> String.join " / "


panel m =
    let
        s =
            m.state

        line =
            Inspection.level (Just True)

        info () =
            case m.report of
                Nothing ->
                    [ div [ class "desc" ] [ text "No verification report for this build." ] ]

                Just r ->
                    [ line "Static assembly" (String.fromInt r.pairs ++ " pairs checked"), line "Escapement sweep" (String.fromInt r.poses ++ " poses · fork, roller & wheel"), line "Winding stops" (String.fromInt r.stops ++ " overtravel checks"), line "Click & return spring" (String.fromInt r.clickPoses ++ " poses · seat, pin & beak"), line "Clutch slip" (String.fromInt r.slipPoses ++ " poses · backward turn"), line "Winding pinion & crown wheel" (String.fromInt r.windingPoses ++ " poses · one tooth"), line "Crown pull" (String.fromInt r.pullPoses ++ " poses · stem, lever, yoke & springs"), line "Clutch & setting wheel" (String.fromInt r.settingPoses ++ " poses · crown out"), div [ class "caption" ] [ text "GEAR MESH · 16 PHASES" ] ] ++ List.map (\label -> line label "Clearance + flank engagement") r.meshes

        measured gap =
            Inspection.stackRow (Area gap.key) (pairName m.parts gap.key) "Minimum gap" (fixed 1 (gap.mm * 1000) ++ " µm")

        report () =
            div [ class "level-list" ] ([ div [ class "caption" ] [ text "NOMINAL VERIFICATION" ], line "Solid validity" (String.fromInt (List.length m.parts) ++ " components · Open CASCADE") ] ++ info () ++ [ div [ class "caption" ] [ text "NATIVE CONTACT PAIRS" ] ] ++ List.map measured m.kernel.gaps ++ [ p [ class "desc" ] [ text "Nominal checks only." ] ])

        row p =
            button [ classList [ ( "pair", True ), ( "chosen", s.page == Navigation.CadPart && s.step == p.number ) ], onClick (Inspect p.number) ] [ text p.name, span [] [ text (two p.number) ] ]

        layer p =
            let
                ( lo, hi ) =
                    extent Inspection.AxisZ p
            in
            Inspection.stackRow (Inspect p.number) p.name (fixed 3 lo ++ " … " ++ fixed 3 hi) (fixed 3 (hi - lo) ++ " mm")

        stack () =
            div [ class "stack-list" ] ([ div [ class "caption" ] [ text "VERTICAL STACK · MM" ], p [ class "desc" ] [ text "Nominal Z limits and thickness. The dial seat is at −1.05 mm. Overlapping spans are not additive." ] ] ++ List.map layer (List.sortBy (extent Inspection.AxisZ >> Tuple.first) m.parts))

        lab () =
            div [ class "cad-lab" ]
                [ div [ class "caption" ] [ text "LIVE PERTURBATION LAB" ]
                , p [ class "desc" ] [ text ("Shift one component along Z and intersect its solids with the other " ++ String.fromInt (List.length m.parts - 1) ++ " components. Overlaps above 0.00001 mm³ per solid pair appear in red.") ]
                , select [ class "probe", attribute "aria-label" "Test component", onInput Probe ] (List.map (\p -> option [ value p.id, selected (s.probe == p.id) ] [ text p.name ]) m.parts)
                , div [ class "tol-slider" ] [ div [ class "caption" ] [ text "Z OFFSET", span [] [ text (String.fromInt s.shift ++ " µm") ] ], input [ type_ "range", Html.Attributes.min "-200", Html.Attributes.max "200", value (String.fromInt s.shift), attribute "aria-label" "Z offset in micrometres", onInput (String.toInt >> Maybe.withDefault 0 >> Shift) ] [] ]
                , div [ class "actions" ] [ button [ class "outline", disabled (not m.kernel.ready), onClick (CadAction Trial) ] [ text "Run Open CASCADE" ], button [ class "outline", onClick (Shift 0) ] [ text "Reset" ] ]
                , p [ class "desc" ] [ text "The section plane affects the preview only. Checks use complete solids. STEP exports the nominal assembly." ]
                ]
    in
    Inspection.panel s.cadPage
        CadPage
        Inspection.tabs
        [ if s.cadPage == Inspection.Parts then
            div [] (button [ class "pair", onClick FullMovement ] [ text "Full movement" ] :: List.map row m.parts)

          else if s.cadPage == Inspection.Stack then
            stack ()

          else if s.cadPage == Inspection.Tolerances then
            lab ()

          else
            report ()
        ]
        [ if s.page == Navigation.CadPart then
            let
                p =
                    selectedPart m

                ( lo, hi ) =
                    extent Inspection.AxisZ p

                count =
                    List.drop (p.number - 1) m.kernel.counts |> List.head |> Maybe.map String.fromInt |> Maybe.withDefault "…"
            in
            div [ class "details" ] [ div [ class "caption selection" ] [ h2 [] [ text p.name ] ], spec "B-Rep faces" count, spec "Volume sum" (p.volume ++ " mm³"), spec "Z extent · mm" (fixed 3 lo ++ " … " ++ fixed 3 hi) ]

          else
            text ""
        , div [ class "cad-footer" ]
            [ div [ classList [ ( "level-detail kernel-status", True ), ( "collision", String.startsWith "Overlap:" m.kernel.message ) ], attribute "role" "status" ] [ text m.kernel.message ]
            , if s.page == Navigation.CadPart then
                button [ class "outline repository", disabled (not m.kernel.ready), onClick (CadAction ExportStep) ] [ icon "Download", text "Export part STEP" ]

              else if m.hasStep then
                a [ class "outline repository", href "./st-36.step", attribute "download" "ST36.step" ] [ icon "Download", text "Export STEP" ]

              else
                text ""
            ]
        ]


dock m =
    let
        s =
            m.state

        section =
            let
                ( lo, hi ) =
                    limits m s.section

                tools =
                    if s.cadPage == Inspection.Tolerances || s.page == Navigation.CadPart then
                        text "Section"

                    else
                        Ui.choices "segmented cad-tools" s.control Control Inspection.controls

                adjust n label =
                    button [ onClick (CrownAction (Crown.Adjust n)) ] [ text label ]
            in
            div [ class "card control-row" ]
                (tools
                    :: (case s.control of
                            Inspection.Cycle ->
                                [ tool "Minus" "Previous pose" (Cycle (modBy Lever.studyPoses (s.cycle - 1))), input [ type_ "range", Html.Attributes.max (String.fromInt (Lever.studyPoses - 1)), attribute "aria-label" "Escapement pose", value (String.fromInt s.cycle), onInput (String.toInt >> Maybe.withDefault 0 >> Cycle) ] [], span [ class "readout" ] [ text (String.fromInt (s.cycle + 1) ++ "/" ++ String.fromInt Lever.studyPoses) ], tool "Plus" "Next pose" (Cycle (modBy Lever.studyPoses (s.cycle + 1))) ]

                            Inspection.Crown ->
                                [ div [ class "segmented" ] [ button [ onClick (CrownAction (Crown.Pull Crown.In)) ] [ text "In" ], button [ onClick (CrownAction (Crown.Pull Crown.Time)) ] [ text "Time" ] ]
                                , span [ class "readout" ] [ text (Crown.readout (elapsed m) m.crown) ]
                                , if m.crown.position == Crown.Time then
                                    div [ class "segmented" ] [ adjust -60 "−1 h", adjust -1 "−1 m", adjust 1 "+1 m", adjust 60 "+1 h" ]

                                  else
                                    button [ class "outline", onClick (CrownAction Crown.WindTurn) ] [ text "Wind one turn" ]
                                ]

                            _ ->
                                Inspection.section
                                    { active = s.section
                                    , select = Section
                                    , limits = ( lo, hi )
                                    , step = 0.001
                                    , position = s.cut
                                    , precision = 3
                                    , move = String.toFloat >> Maybe.withDefault 0 >> Cut
                                    , actions =
                                        if s.cadPage == Inspection.Tolerances then
                                            []

                                        else
                                            [ button [ class "outline", disabled (not m.kernel.ready), onClick (CadAction Slice), title "Cut exact solids in Open CASCADE" ] [ text "Cut" ] ]
                                    }
                       )
                )
    in
    section


picker m =
    let
        s =
            m.state

        opts =
            List.map (\p -> ( String.fromInt p.number, two p.number ++ " · " ++ p.name )) m.parts
    in
    Picker.view "Area of the movement"
        (\v ->
            case String.toInt v of
                Just n ->
                    Inspect n

                Nothing ->
                    Area v
        )
        (if s.page == Navigation.CadPart then
            String.fromInt s.step

         else
            s.area
        )
        [ ( "", [ ( "", "Full movement" ) ] ), ( "Subsystems", [ ( "barrel", "Open barrel & winding" ), ( "train", "Going train" ), ( "escape", "Escapement" ), ( "balance", "Balance complete" ), ( "upper", "Upper shock setting" ), ( "lower", "Lower shock setting" ), ( "keyless", "Keyless & motion work" ) ] ), ( "Contact pairs", List.map (\gap -> ( gap.key, pairName m.parts gap.key )) m.kernel.gaps ), ( "Components", opts ) ]
