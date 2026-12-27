module Session exposing (CadStatus, Entry, Flags, Job(..), Model, Msg(..), dialWorks, extent, groupIds, groups, init, isolated, layerIds, limits, selectedPart)

import Balance
import Bench
import Crown
import Disassembly
import Mainspring
import Mesh
import Profile
import References
import Studio.Exploded as Exploded
import Studio.Format as Format
import Studio.Inspection as Inspection
import Studio.Layers as Layers
import Studio.Navigation as Navigation
import Studio.Overlay as Overlay
import Studio.Shell as Shell
import Time
import Watch.Acoustics as Sound
import Workspace exposing (State)


type alias CadStatus =
    { ready : Bool, message : String, counts : List Int, gaps : List { key : String, mm : Float } }


type alias Entry =
    { number : Int, id : String, name : String, group : String, layer : String, finish : String, volume : String, dimensions : String, solids : Int, bounds : List (List Float) }


type alias Report =
    { pairs : Int, stops : Int, poses : Int, clickPoses : Int, slipPoses : Int, windingPoses : Int, pullPoses : Int, settingPoses : Int, meshes : List String }


type alias Flags =
    { parts : List Entry, tab : String, report : Maybe Report }


type alias Model =
    { state : State
    , parts : List Entry
    , steps : List Disassembly.Step
    , hover : Int
    , sidebar : Bool
    , focus : Bool
    , overlay : Overlay.State String
    , notes : Bool
    , report : Maybe Report
    , hasStep : Bool
    , bench : Bench.State
    , balance : Balance.State
    , sound : Sound.State
    , zone : Time.Zone
    , lastFrame : Maybe Time.Posix
    , crown : Crown.State
    , reserve : Float
    , playing : Bool
    , speed : Float
    , stackSpread : Int
    , mesh : Mesh.State
    , kernel : CadStatus
    }


type Msg
    = Tab Navigation.Page
    | Navigate Navigation.Page
    | Orbit { x : Float, y : Float }
    | Inspect Int
    | Over Int
    | Mode Exploded.Section
    | FullMovement
    | Spread Int
    | Flip
    | Cam Float
    | Sidebar
    | Focus
    | Key Shell.Shortcut
    | OverlayMsg Overlay.Msg
    | Finish Bool
    | ToggleSound
    | Hide String
    | Select String
    | Isolate
    | Notes
    | Study Bench.Msg
    | Lens Mesh.Msg
    | Play
    | Speed Float
    | Step
    | Tick Time.Posix
    | Sync
    | Clock Time.Zone Time.Posix
    | Refresh
    | CrownAction Crown.Action
    | ShowPower
    | Wind Float
    | Reserve String
    | CadPage Inspection.Tab
    | CadResult CadStatus
    | StepFound Bool
    | CadAction Job
    | Section Inspection.SectionAxis
    | Cut Float
    | Ghost
    | Area String
    | Control Inspection.Control
    | Cycle Int
    | Probe String
    | Shift Int


type Job
    = Trial
    | ExportStep
    | Slice


init : Navigation.Page -> Flags -> Model
init destination flags =
    let
        initialReserve =
            0.75 * Mainspring.capacity
    in
    { zone = Time.utc
    , lastFrame = Nothing
    , state = Workspace.initial destination
    , parts = flags.parts
    , steps = Disassembly.plan flags.parts
    , hover = 0
    , sidebar = False
    , focus = False
    , overlay = Overlay.initial identity References.assembled
    , notes = False
    , report = flags.report
    , hasStep = False
    , bench = Bench.initial
    , balance = Balance.initial initialReserve
    , sound = Sound.initial
    , crown = Crown.initial
    , reserve = initialReserve
    , playing = True
    , speed = 1
    , stackSpread = 82
    , mesh = Mesh.initial
    , kernel = CadStatus False "Open CASCADE · loading" [] []
    }


selectedPart m =
    List.drop (m.state.step - 1) m.parts |> List.head |> Maybe.withDefault (Entry 1 "" "" "" "" "" "" "" 0 [])


dialWorks =
    "Dial-side works"


groups tab =
    let
        plate =
            ( "Mainplate", "Disc3", "Turn the plate over to compare the counterbored bridge holes and wheel seats with the stepped barrel well and recessed dial-foot clamps." )
    in
    if tab == Navigation.Dial then
        [ ( "Hands", "Watch", "Hour and minute hands at the centre, with small seconds at nine." ), ( "Dial", "CircleDot", "A cut stencil sits over a luminous carrier." ), ( dialWorks, "SlidersHorizontal", "Pull the crown to engage the setting wheels. The minute wheel and its pinion reduce the motion of the minute hand by twelve at the hour hand." ), plate ]

    else
        [ ( "Winding", "GearPair", "The crown wheel turns the ratchet. The click blocks reverse travel." ), ( "Bridges", "Layers", "Separate barrel, train and escape-wheel bridges support the pivots. The balance has its own cock." ), ( "Barrel", "Orbit", "The spring has fixed ends at the arbor and drum." ), ( "Balance", "Aperture", "A three-arm balance oscillates at " ++ Format.frequency Profile.reference.rate ++ ". Isolate it and flip to see the double roller and impulse jewel beneath the wheel." ), ( "Wheel train", "Cog", "The centre wheel drives the third wheel and then the small-seconds arbor." ), ( "Escapement", "GitFork", "The two pallet stones alternately lock and release the fifteen-tooth escape wheel." ), plate ]


groupIds tab =
    List.map (\( name, _, _ ) -> name) (groups tab)


layerIds =
    let
        front =
            groupIds Navigation.Dial
    in
    front ++ List.filter (\name -> not (List.member name front)) (groupIds Navigation.Back)


isolated s =
    Layers.isolated layerIds s.layers


extent axis p =
    let
        index =
            if axis == Inspection.AxisX then
                0

            else if axis == Inspection.AxisY then
                1

            else
                2

        at coords =
            List.drop index coords |> List.head |> Maybe.withDefault 0
    in
    case p.bounds of
        [ lo, hi ] ->
            ( at lo, at hi )

        _ ->
            ( 0, 0 )


limits m axis =
    let
        ids =
            String.split "+" m.state.area

        parts =
            if m.state.page == Navigation.CadPart then
                [ selectedPart m ]

            else if String.contains "+" m.state.area then
                List.filter (\p -> List.member p.id ids) m.parts

            else
                m.parts
    in
    List.map (extent axis) parts |> List.foldl (\( a, b ) ( lo, hi ) -> ( Basics.min a lo, Basics.max b hi )) ( 100, -100 )
