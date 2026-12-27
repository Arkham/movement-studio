module Session exposing (Display(..), Inspection(..), Model, Msg(..), activeTab, elapsed, exploded, guided, init, isBench, isMesh, isOverlay, isolated, layerIds, live, orderedParts, sequence, tray)

import Bench
import Dynamics
import Exploded
import Inspection as CadInspection
import Json.Encode as E
import Manual
import Mesh
import Profile exposing (Profile)
import Studio.Exploded as Exhibit
import Studio.Layers as Layers
import Studio.Navigation as Navigation
import Studio.Overlay as Overlay
import Time
import Viewport
import Watch.Acoustics as Sound
import Watch.Timebase as Timebase


type Display
    = Watch
    | Construction


type Inspection
    = Assembly Display
    | Teeth Mesh.State
    | Regulator Bench.State
    | Overlays (Overlay.State E.Value)
    | CadView CadInspection.State


type alias Model =
    { profile : Profile
    , layers : Layers.State
    , dial : Bool
    , playing : Bool
    , speed : Float
    , sidebar : Bool
    , focus : Bool
    , viewport : Viewport.State
    , sound : Sound.State
    , physics : Dynamics.State
    , manual : Manual.State
    , inspection : Inspection
    , zone : Time.Zone
    , now : Time.Posix
    , lastFrame : Maybe Time.Posix
    }


type alias Part =
    { id : String, icon : String, name : String, page : Int, detail : String }


parts p =
    [ Part "pointers" "Watch" "Hands" 2 "Faceted baton hour and minute hands with cream lume, plus sweep seconds hand pressed directly onto the fourth wheel arbor."
    , Part "dial" "CircleDot" "Dial" 2 "Blue linen 809LR dial with raised Seiko wordmark, applied baton indices, brazed dial feet, and central hand-pipe bore."
    , Part "calendar" "CalendarDays" "Calendar" 2 "Day star and date ring, the date-dial guard, the day jumper, and the date and day fingers that sweep over the guard."
    , Part "stem" "SlidersHorizontal" "Dial-side works" 2 "Everything beneath the guard: keyless works, motion works, the 24-hour driving wheel, date jumper and push-crown day corrector. Drag the crown to pull it out or turn it."
    , Part "main-plate" "CircleDot" "Main plate" 3 "The foundation of the movement, with machined recesses, locating pins and lower jewel bearings."
    , Part "bridges" "Layers" "Bridges" 3 "The train and center bridges and the pallet cock support the upper pivots."
    , Part "escape" "GitFork" "Escapement" 3 "The hollowed pallet fork alternately locks and impulses the 15-tooth club escape wheel six times per second."
    , Part "balance" "Aperture" "Balance complete" 3 ("The wheel, hairspring, regulator and balance cock lift together. The spiral hairspring returns the Glucydur balance toward center, giving " ++ String.fromFloat (Timebase.hertz p.rate) ++ " oscillations per second.")
    , Part "train" "Cog" "Gear train" 3 "Center wheel (1 rev/h), third wheel, and fourth wheel (1 rev/min) transmit SPRON 100 barrel torque to the escapement."
    , Part "barrel" "Disc3" "Mainspring barrel" 3 "Steel 84T barrel housing the 0.95 × 0.115 × 380 mm SPRON 100 mainspring and automatic slipping bridle."
    , Part "rotor" "Orbit" "Automatic winding" 3 "Gravity-driven oscillating weight and asymmetric Magic Lever winding the mainspring in both directions."
    ]


orderedParts m =
    let
        allParts =
            parts m.profile

        order =
            if m.dial then
                [ "pointers", "dial", "calendar", "stem", "main-plate" ]

            else
                [ "rotor", "bridges", "barrel", "balance", "train", "escape", "main-plate" ]

        find id =
            List.head (List.filter (\a -> a.id == id) allParts)
    in
    List.filterMap find order


init : Profile -> Model
init p =
    { profile = p
    , layers = Layers.initial
    , dial = True
    , playing = True
    , speed = 1
    , sidebar = False
    , focus = False
    , viewport = Viewport.initial
    , sound = Sound.initial
    , physics = Dynamics.initial
    , manual = Manual.initial
    , inspection = Assembly Watch
    , zone = Time.utc
    , now = Time.millisToPosix 0
    , lastFrame = Nothing
    }


type Msg
    = Select String
    | ShowPower String
    | Toggle String
    | Isolate
    | Play
    | ToggleSound
    | Go Navigation.Page
    | OverlayMsg Overlay.Msg
    | CadMsg CadInspection.Msg
    | Study Bench.Msg
    | Lens Mesh.Msg
    | Speed Float
    | Build Exploded.Msg
    | RestoreTab Navigation.Page
    | Camera Viewport.Msg
    | Pdf Manual.Msg
    | Beat
    | Reserve String
    | Frame Time.Posix
    | Clock Time.Zone Time.Posix
    | Refresh
    | Sync
    | Escape
    | Sidebar
    | Focus


activeTab : Model -> Navigation.Page
activeTab m =
    case m.inspection of
        Assembly Watch ->
            Navigation.face m.dial

        Assembly Construction ->
            case m.viewport.exhibit.mode of
                Exploded.Stack ->
                    Navigation.Exploded Exhibit.Stack

                Exploded.Tray ->
                    Navigation.Exploded Exhibit.Tray

                Exploded.Sequence _ ->
                    Navigation.Exploded Exhibit.Sequence

        Teeth _ ->
            Navigation.Meshing

        Regulator _ ->
            Navigation.Escapement

        Overlays _ ->
            Navigation.Overlay

        CadView _ ->
            Navigation.Cad


exploded m =
    Navigation.construction (activeTab m)


sequence m =
    if exploded m then
        Exploded.sequence m.viewport.exhibit.mode

    else
        Nothing


guided m =
    sequence m /= Nothing


tray m =
    exploded m && m.viewport.exhibit.mode == Exploded.Tray


layerIds =
    List.map .id (parts Profile.reference)


isolated m =
    Layers.isolated layerIds m.layers


elapsed m =
    Timebase.seconds m.profile.rate (Dynamics.sample m.physics).release


isOverlay m =
    activeTab m == Navigation.Overlay


isMesh m =
    activeTab m == Navigation.Meshing


isBench m =
    activeTab m == Navigation.Escapement


live m =
    case m.inspection of
        Regulator state ->
            not state.expanded

        _ ->
            False
