module Acoustics exposing (advance, study)

import Balance
import Bench
import Lever
import Watch.Acoustics as Sound


swing beats sample =
    Sound.Swing beats (toFloat (floor beats) + sample.stroke)


advance : Float -> Bool -> Balance.State -> Balance.State -> Sound.State -> Sound.State
advance seconds powered before after sound =
    if not sound.enabled || before.held || after.held || seconds <= 0 then
        sound

    else
        Sound.contacts seconds
            { lift = Lever.lift, arc = after.arc, strength = after.arc / Lever.amplitude, powered = powered }
            (swing before.beats (Balance.sample before))
            (swing after.beats (Balance.sample after))
            |> (\hits -> Sound.play hits sound)


study : Float -> Bench.State -> Bench.State -> Sound.State -> Sound.State
study seconds before after sound =
    if sound.enabled then
        Sound.contacts seconds
            { lift = Lever.lift, arc = degrees after.amplitude, strength = 1, powered = True }
            (swing before.beats (Bench.sample before))
            (swing after.beats (Bench.sample after))
            |> (\hits -> Sound.play hits sound)

    else
        sound
