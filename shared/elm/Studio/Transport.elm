module Studio.Transport exposing (Mode(..), Status(..), output, status, view)

import Html exposing (Html, button, div, node, text)
import Html.Attributes exposing (attribute, class, classList, hidden, property, style, title)
import Html.Events exposing (onClick)
import Json.Encode as E
import Studio.Ui exposing (btn, icon, pressed, tool)
import Watch.Acoustics as Sound
import Watch.Timebase as Timebase


type Mode msg
    = Movement Int Float
    | Escapement (Html msg)
    | Meshing (Html msg)


type Status
    = Stopped
    | Starting
    | Coasting
    | Paused
    | Running
    | Clock Bool


status : Maybe msg -> msg -> Status -> Html msg
status sync play current =
    let
        label =
            case current of
                Stopped ->
                    "Stopped"

                Starting ->
                    "Starting"

                Coasting ->
                    "Coasting"

                Paused ->
                    "Paused"

                Running ->
                    "Running"

                Clock True ->
                    "Local time"

                Clock False ->
                    "Sync time"

        ( action, hint ) =
            case sync of
                Just reset ->
                    ( reset, "Sync with browser local time" )

                Nothing ->
                    ( play, "Toggle playback" )
    in
    btn "status" action hint [ Html.span [] [], text label ]


type alias Controls msg =
    { playing : Bool, play : msg, step : msg, speed : Float, setSpeed : Float -> msg, sound : Bool, toggleSound : msg, restart : Maybe String }


output : Sound.State -> Html msg
output sound =
    node "watch-audio" [ hidden True, property "enabled" (E.bool sound.enabled), property "queue" sound.queue ] []


speaker on toggle =
    let
        label =
            if on then
                "Mute sound"

            else
                "Enable sound"
    in
    button [ class "tool speaker", attribute "data-sound" "", title label, attribute "aria-label" label, pressed on, onClick toggle ]
        [ icon
            (if on then
                "Volume2"

             else
                "VolumeX"
            )
        ]


pulse rate beats =
    div [ class "pulse" ]
        [ node "beat-scope" [ style "background-position-x" (String.fromFloat (-18 * (beats - toFloat (floor beats))) ++ "px") ] []
        , text (String.fromFloat (Timebase.beatsPerSecond rate) ++ " bps")
        ]


view : Controls msg -> Mode msg -> Html msg
view o mode =
    let
        play =
            if o.playing then
                "Pause"

            else
                "Play"

        speed v =
            let
                label =
                    String.fromFloat v ++ "×"
            in
            button [ classList [ ( "speed", True ), ( "active", v == o.speed ) ], pressed (v == o.speed), onClick (o.setSpeed v) ] [ text label ]

        ( step, sound, detail ) =
            case mode of
                Movement rate beats ->
                    ( "Advance one beat", speaker o.sound o.toggleSound, pulse rate beats )

                Escapement scrubber ->
                    ( "Advance one phase", speaker o.sound o.toggleSound, scrubber )

                Meshing scrubber ->
                    ( "Advance phase", text "", scrubber )
    in
    div [ class "transport" ]
        [ btn "play" o.play (Maybe.withDefault play o.restart) [ icon play ]
        , tool "StepForward" step o.step
        , sound
        , div [ class "divider" ] []
        , div [ class "speeds" ] (List.map speed [ 0.1, 0.5, 1, 5 ])
        , div [ class "divider" ] []
        , detail
        ]
