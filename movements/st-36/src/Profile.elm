module Profile exposing (beatsPerSecond, reference)

import Watch.Timebase as Timebase


reference : { name : String, rate : Int, jewels : Int }
reference =
    { name = "Sea-Gull ST36", rate = 21600, jewels = 17 }


beatsPerSecond : Float
beatsPerSecond =
    Timebase.beatsPerSecond reference.rate
