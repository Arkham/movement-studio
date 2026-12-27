module Disassembly exposing (Kind(..), Step, at, kind, last, plan)

import Watch.Disassembly as Plan


type Kind
    = Single
    | Screws


type alias Step =
    Plan.Step { id : String, name : String, number : Int }


kind : Step -> Kind
kind step =
    if List.isEmpty step.rest then
        Single

    else
        Screws


last : Step -> Int
last step =
    List.foldl (\part _ -> part.number) step.first.number step.rest


join part next =
    case ( part.id, next.id ) of
        ( "forkBolt0", "forkBolt1" ) ->
            Just "Pallet bridge screws"

        ( "barrelBolt0", "barrelBolt1" ) ->
            Just "Barrel bridge screws"

        ( "trainBolt0", "trainBolt1" ) ->
            Just "Train bridge screws"

        ( "trainBolt1", "trainBolt2" ) ->
            Just "Train bridge screws"

        _ ->
            Nothing


plan : List { a | id : String, number : Int, name : String } -> List Step
plan parts =
    parts
        |> List.map (\p -> { id = p.id, number = p.number, name = p.name })
        |> Plan.plan join


at : Int -> List Step -> Step
at number steps =
    Plan.find number steps
        |> Maybe.withDefault (Plan.Step number "" { number = number, name = "", id = "" } [])
