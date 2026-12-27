module Watch.Timebase exposing (angularSpeed, beatsPerSecond, hertz, localSeconds, seconds)

import Time


{-| One vibration advances the lever one beat, or half a balance oscillation.
Rates are vibrations per hour.
-}
beatsPerSecond : Int -> Float
beatsPerSecond rate =
    toFloat rate / 3600


hertz : Int -> Float
hertz rate =
    beatsPerSecond rate / 2


angularSpeed : Int -> Float
angularSpeed rate =
    pi * toFloat rate / 3600


seconds : Int -> Float -> Float
seconds rate beats =
    beats * 3600 / toFloat rate


{-| Snap the whole local time to the last beat. A 19,800 vph movement
has 5.5 beats per second, so odd seconds do not start on a beat.
-}
localSeconds : Int -> Time.Zone -> Time.Posix -> Float
localSeconds rate zone now =
    let
        whole =
            Time.toHour zone now * 3600 + Time.toMinute zone now * 60 + Time.toSecond zone now

        millis =
            whole * 1000 + Time.toMillis zone now

        beats =
            floor (toFloat millis * toFloat rate / 3600000)
    in
    seconds rate (toFloat beats)
