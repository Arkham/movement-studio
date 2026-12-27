module References exposing (assembled, pairs, scene, stage)

import AutomaticSubsystem
import Catalogue
import Crown
import Dynamics
import Geometry exposing (vec)
import Html exposing (Html, node)
import Html.Attributes exposing (attribute, classList, property)
import Json.Encode as E
import Movement
import Profile
import Studio.Overlay exposing (Mode(..), Pair, Source(..), State)
import Viewport
import Winding


gallery =
    Link "Photo · 17jewels" "https://17jewels.info/movements/s/seiko/seiko-7009a/"


assembled =
    Pair "rotor" "Assembled back" "Follow the curved window, bearing and rivets around the oscillating weight." gallery


pairs =
    [ assembled
    , Pair "click" "Rotor removed" "Compare the bridge screws, the two pawls and the fourth wheel crossing above the balance rim." gallery
    , Pair "plate" "Main plate" "Compare the stepped rim and bearing seats. The photo retains the stem and case hardware." gallery
    , Pair "pawl" "Magic Lever" "The loose arms are relaxed. Compare the metal eye, short hook and longer paddle." Supplied
    , Pair "fork" "Pallet bridge" "Follow the lip around each counterbore and the narrow second ledge on the right." Supplied
    , Pair "disk" "Day and date" "Compare the printing and unequal service holes with the calendar set to LUN 19." gallery
    ]



-- Hold the mechanism at the photographed orientation. Use the same
-- movement pose and service steps as the watch and exploded views.


scene id =
    let
        visible step =
            case id of
                "plate" ->
                    step == 0

                "fork" ->
                    step == 33

                "pawl" ->
                    step == 41

                "disk" ->
                    step == 0 || step >= 3

                _ ->
                    step == 0 || (step > 12 && step /= 15 && (id /= "click" || step /= 25))

        angle =
            case id of
                "click" ->
                    -37

                "rotor" ->
                    15

                _ ->
                    0

        rotation =
            case id of
                "disk" ->
                    [ 0, pi, 0 ]

                "pawl" ->
                    [ pi, 0, AutomaticSubsystem.magicLever.photoAngle ]

                _ ->
                    [ 0, 0, degrees -30 ]

        initialCrown =
            Crown.initial

        crown =
            { initialCrown | epoch = 43200, localDate = 18, days = 1, cover = Crown.Discs }

        release =
            if id == "pawl" then
                vec AutomaticSubsystem.magicLever.release

            else
                E.null
    in
    E.object
        [ ( "id", E.string id )
        , ( "pose", Movement.pose Profile.reference Dynamics.initial (Winding.rotate (degrees angle) Winding.initial) crown )
        , ( "layout", E.object (0 :: Catalogue.numbers |> List.filter visible |> List.map (\n -> ( String.fromInt n, E.int 0 ))) )
        , ( "rotation", vec rotation )
        , ( "position", vec [ 0, 0, 0 ] )
        , ( "spacing", E.int 0 )
        , ( "releasePawls", release )
        , ( "hidden", E.list E.string [] )
        ]


stage : State E.Value -> Html msg
stage state =
    let
        modeName =
            case state.mode of
                Fade ->
                    "fade"

                Edges ->
                    "edges"

                Colour ->
                    "colour"
    in
    node "photo-overlay"
        [ property "world" Viewport.world
        , property "comparison" state.frame
        , attribute "mode" modeName
        , attribute "blend" (String.fromInt state.opacity)
        , classList [ ( "enlarged", state.zoomed ) ]
        , attribute "role" "img"
        , attribute "aria-label" (state.pair.title ++ ". " ++ state.pair.detail)
        ]
        []
