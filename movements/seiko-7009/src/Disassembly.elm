module Disassembly exposing (Step, find, plan, remaining)

import Catalogue
import Watch.Disassembly as Plan


type alias Step =
    Plan.Step Catalogue.Entry


{-| The guide already groups hands and matching screws into single figures.
Each figure selects a scene layer, not necessarily a whole CAD body.
-}
plan : List Step
plan =
    Plan.plan (\_ _ -> Nothing) Catalogue.entries


find : Int -> Maybe Step
find number =
    Plan.find number plan


remaining : Step -> List Int
remaining step =
    0 :: List.map .number (Plan.remaining step plan)
