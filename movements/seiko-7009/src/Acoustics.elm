module Acoustics exposing (advance, crownClick, events)

import Dynamics
import Lever
import Watch.Acoustics as Sound exposing (Hit, State)


crownClick : Int -> State -> State
crownClick clip =
    case clip of
        6 ->
            Sound.play [ Hit 6 0 0.72, Hit 8 0.012 0.24 ]

        7 ->
            Sound.play [ Hit 7 0 0.8 ]

        _ ->
            Sound.play [ Hit 8 0 0.65 ]


events : Float -> Dynamics.State -> Dynamics.State -> List Hit
events seconds before after =
    let
        swing s =
            Sound.Swing (Dynamics.number s) (toFloat s.half + (Dynamics.sample s).stroke)

        arc =
            Dynamics.amplitude after
    in
    Sound.contacts seconds
        { lift = Lever.lift, arc = arc, strength = arc / Lever.amplitude, powered = after.drive && after.reserve > 0 }
        (swing before)
        (swing after)


advance seconds before after sound =
    if sound.enabled then
        Sound.play (events seconds before after) sound

    else
        sound
