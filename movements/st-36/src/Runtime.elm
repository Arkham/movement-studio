port module Runtime exposing (camera, command, draw, frame, orbitView, send, subscriptions)

import Crown
import Disassembly
import Drive
import Mesh
import Session exposing (CadStatus, Job(..), Model, Msg(..))
import Simulation
import Studio.Exploded as Exploded
import Studio.Inspection as Inspection
import Studio.Layers as Layers
import Studio.Meshing as Meshing
import Studio.Navigation as Navigation
import Studio.Overlay as Overlay
import Studio.Shell as Shell
import Watch.Disassembly as Plan
import Workspace


type alias Wire =
    { tab : String
    , mode : String
    , section : String
    , operable : Bool
    , control : String
    , cadPage : String
    , step : Int
    , removal : Maybe { selected : List Int, remaining : List Int }
    , photo : String
    , blend : Int
    , compare : Int
    , reverse : Bool
    , spread : Int
    , zoomed : Bool
    , metal : Bool
    , layers : Layers.State
    , lens : String
    , labels : Bool
    , cut : Float
    , ghost : Bool
    , area : String
    , cycle : Int
    , probe : String
    , shift : Int
    , pair : Mesh.Frame
    }


snapshot : Model -> Wire
snapshot m =
    let
        s =
            m.state

        photo =
            m.overlay

        removal =
            if s.page == Navigation.Exploded Exploded.Sequence then
                let
                    step =
                        Disassembly.at s.step m.steps
                in
                Just { selected = List.map .number (Plan.members step), remaining = List.map .number (Plan.remaining step m.steps) }

            else
                Nothing

        comparison =
            case photo.mode of
                Overlay.Fade ->
                    0

                Overlay.Edges ->
                    1

                Overlay.Colour ->
                    2
    in
    { tab = Navigation.label s.page
    , mode = Navigation.mode s.page
    , section = Inspection.axisName s.section
    , operable = Workspace.operable s
    , control = Inspection.controlName s.control
    , cadPage = Inspection.tabName s.cadPage
    , step = s.step
    , removal = removal
    , photo = photo.frame
    , blend = photo.opacity
    , compare = comparison
    , reverse = s.reverse
    , spread = s.spread
    , zoomed = photo.zoomed
    , metal = s.metal
    , layers = s.layers
    , lens = m.bench.lens
    , labels = m.bench.labels
    , cut = s.cut
    , ghost = s.ghost
    , area = s.area
    , cycle = s.cycle
    , probe = s.probe
    , shift = s.shift
    , pair = Mesh.frame m.mesh
    }


port cadStatus : (CadStatus -> msg) -> Sub msg


port stepFound : (Bool -> msg) -> Sub msg


port cadCommand : { action : String, state : Wire } -> Cmd msg


port meshSize : ({ width : Float, height : Float } -> msg) -> Sub msg


port meshZoom : (Float -> msg) -> Sub msg


port meshDrag : (Float -> msg) -> Sub msg


port orbit : ({ x : Float, y : Float } -> msg) -> Sub msg


port render : { state : Wire, fromOrbit : Bool } -> Cmd msg


draw m =
    render { state = snapshot m, fromOrbit = False }


orbitView m =
    render { state = snapshot m, fromOrbit = True }


port animate : Drive.Frame -> Cmd msg


port crownDrag : ({ along : Float, across : Float } -> msg) -> Sub msg


port crownRelease : (Bool -> msg) -> Sub msg


port crownTurn : (Float -> msg) -> Sub msg


port picked : (Int -> msg) -> Sub msg


port camera : Float -> Cmd msg


frame : Model -> Cmd msg
frame m =
    animate (Simulation.pose m)


command : Job -> Model -> Cmd msg
command job m =
    let
        token =
            case job of
                Trial ->
                    "trial"

                Slice ->
                    "section"

                ExportStep ->
                    "export-step"
    in
    cadCommand { action = token, state = snapshot m }


send : Model -> ( Model, Cmd msg )
send m =
    ( m, Cmd.batch [ draw m, frame m ] )


subscriptions : Model -> Sub Msg
subscriptions m =
    Sub.batch
        [ picked Inspect
        , crownDrag (\v -> CrownAction (Crown.Drag v.along v.across))
        , crownRelease (Crown.Release >> CrownAction)
        , crownTurn (Crown.Turn >> CrownAction)
        , orbit Orbit
        , cadStatus CadResult
        , stepFound StepFound
        , meshDrag (Meshing.Drag >> Lens)
        , meshSize (Meshing.Resize >> Lens)
        , meshZoom (Meshing.Zoom >> Lens)
        , Shell.clock (Simulation.animating m) Tick Refresh
        ]
