module Workspace exposing (State, assembly, detail, initial, operable, overlay, tray)

import Studio.Exploded as Exploded
import Studio.Inspection as Inspection
import Studio.Layers as Layers
import Studio.Navigation as Navigation


type alias State =
    { page : Navigation.Page
    , section : Inspection.SectionAxis
    , control : Inspection.Control
    , cadPage : Inspection.Tab
    , step : Int
    , reverse : Bool
    , spread : Int
    , metal : Bool
    , layers : Layers.State
    , cut : Float
    , ghost : Bool
    , area : String
    , cycle : Int
    , probe : String
    , shift : Int
    }


initial : Navigation.Page -> State
initial page =
    { page = page
    , step = 1
    , reverse = page == Navigation.Escapement
    , spread =
        if Navigation.inspection page then
            0

        else
            82
    , metal = True
    , layers = Layers.initial
    , section = Inspection.Off
    , cut = 0
    , ghost = False
    , area = ""
    , control = Inspection.Section
    , cycle = 0
    , probe = "staff"
    , shift = 0
    , cadPage = Inspection.Overview
    }


assembly s =
    Navigation.assembly s.page


operable s =
    assembly s || (s.page == Navigation.Cad && s.cadPage /= Inspection.Tolerances && s.control /= Inspection.Cycle && s.section == Inspection.Off && s.spread == 0)


tray s =
    s.page == Navigation.Exploded Exploded.Tray


detail s =
    s.page == Navigation.CadPart || s.page == Navigation.Exploded Exploded.Sequence


overlay s =
    s.page == Navigation.Overlay
