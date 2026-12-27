module Studio.Navigation exposing (Capabilities, Page(..), assembly, available, capabilities, construction, dialSide, face, inspection, label, mode, parent, resolve, route, supports, view)

import Html exposing (Html, div, text)
import Html.Attributes exposing (class)
import Studio.Exploded as Exhibit
import Studio.Ui exposing (btn, icon)


type Page
    = Dial
    | Back
    | Exploded Exhibit.Section
    | Escapement
    | Meshing
    | Overlay
    | Cad
    | CadPart


{-| The first page is also the fallback for unavailable deep links.
Submodes are destinations, not additional tabs.
-}
type Capabilities
    = Capabilities Page (List Page)


capabilities : Page -> List Page -> Capabilities
capabilities first rest =
    let
        add page pages =
            let
                root =
                    parent page
            in
            if List.member root pages then
                pages

            else
                root :: pages
    in
    Capabilities (parent first) (List.reverse (List.foldl add [] (first :: rest)))


parent : Page -> Page
parent page =
    case page of
        Exploded _ ->
            Exploded Exhibit.Stack

        CadPart ->
            Cad

        _ ->
            page


available : Capabilities -> List Page
available (Capabilities _ pages) =
    pages


supports : Capabilities -> Page -> Bool
supports features page =
    List.member (parent page) (available features)


assembly : Page -> Bool
assembly page =
    page == Dial || page == Back


inspection : Page -> Bool
inspection page =
    parent page == Cad


construction : Page -> Bool
construction page =
    parent page == Exploded Exhibit.Stack


face dial =
    if dial then
        Dial

    else
        Back


{-| Near edge-on, small pointer movements should not switch the sidebar.
Explicit flips use their destination instead of the intermediate angles.
-}
dialSide : Bool -> { a | x : Float, y : Float } -> Bool
dialSide previous angles =
    let
        normal =
            cos angles.x * cos angles.y
    in
    if abs normal < 0.08 then
        previous

    else
        normal < 0



-- Slugs and renderer tokens are stable even when labels change.


tab page =
    case page of
        Dial ->
            ( "dial", "Dial", "Watch" )

        Back ->
            ( "back", "Back", "Box" )

        Exploded _ ->
            ( "exploded", "Exploded", "Layers" )

        Escapement ->
            ( "escapement", "Escapement", "Aperture" )

        Meshing ->
            ( "meshing", "Meshing", "Cog" )

        Overlay ->
            ( "overlay", "Overlay", "Blend" )

        Cad ->
            ( "cad", "CAD", "Scan" )

        CadPart ->
            tab Cad


label : Page -> String
label page =
    let
        ( _, name, _ ) =
            tab page
    in
    name


mode : Page -> String
mode page =
    case page of
        Exploded Exhibit.Sequence ->
            "Sequence"

        Exploded Exhibit.Stack ->
            "Stack"

        CadPart ->
            "Part"

        _ ->
            ""


route : Page -> String
route page =
    let
        ( slug, _, _ ) =
            tab page
    in
    if page == Exploded Exhibit.Sequence then
        "disassembly"

    else
        slug


resolve : Capabilities -> String -> Page
resolve ((Capabilities fallback pages) as features) slug =
    if slug == "disassembly" && supports features (Exploded Exhibit.Sequence) then
        Exploded Exhibit.Sequence

    else
        List.filter (\page -> route page == slug) pages |> List.head |> Maybe.withDefault fallback


view : Capabilities -> Page -> (Page -> msg) -> Html msg
view features current select =
    let
        button page =
            let
                ( _, name, glyph ) =
                    tab page
            in
            btn
                (if parent current == page then
                    "mode active"

                 else
                    "mode"
                )
                (select page)
                name
                [ icon glyph, text name ]
    in
    div [ class "modes" ] (List.map button (available features))
