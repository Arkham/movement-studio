module Watch.Disassembly exposing (Step, at, find, members, plan, remaining)

{-| The ordinal counts removals, not catalogue figures, CAD bodies or tray positions.
The movement supplies components in removal order and names any adjacent pairs
that leave together.
-}


type alias Step part =
    { ordinal : Int
    , name : String
    , first : part
    , rest : List part
    }


plan : ({ a | name : String } -> { a | name : String } -> Maybe String) -> List { a | name : String } -> List (Step { a | name : String })
plan join parts =
    let
        add part steps =
            let
                separate =
                    Step 0 part.name part [] :: steps
            in
            case steps of
                next :: later ->
                    case join part next.first of
                        Just name ->
                            { next | first = part, rest = members next, name = name } :: later

                        Nothing ->
                            separate

                [] ->
                    separate
    in
    List.foldr add [] parts |> List.indexedMap (\i step -> { step | ordinal = i + 1 })


members : Step part -> List part
members step =
    step.first :: step.rest


find : Int -> List (Step { a | number : Int }) -> Maybe (Step { a | number : Int })
find number =
    List.filter (\step -> List.any (\p -> p.number == number) (members step)) >> List.head


at : Int -> List (Step part) -> Maybe (Step part)
at ordinal steps =
    if ordinal < 1 then
        Nothing

    else
        List.drop (ordinal - 1) steps |> List.head


remaining : Step part -> List (Step part) -> List part
remaining current steps =
    List.drop (current.ordinal - 1) steps |> List.concatMap members
