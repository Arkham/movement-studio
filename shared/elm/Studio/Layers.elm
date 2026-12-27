module Studio.Layers exposing (State, all, initial, isHidden, isolate, isolated, navigate, panel, select, toggle, view)

import Html exposing (Html, aside, div, h2, node, text)
import Html.Attributes exposing (class, classList)
import Studio.Navigation exposing (Page(..))
import Studio.Ui exposing (btn, icon, tool)


{-| Hidden layers are explicit choices. Peeled layers expose a selection
and are replaced only when the user selects another layer.
-}
type alias State =
    { selection : String, hidden : List String, peeled : List String }


all : String
all =
    "all"


initial : State
initial =
    State all [] []


navigate : Page -> Page -> State -> State
navigate from to state =
    case ( from, to ) of
        ( Dial, Back ) ->
            state

        ( Back, Dial ) ->
            state

        _ ->
            initial


select : List String -> String -> State -> State
select order id state =
    let
        before ids =
            case ids of
                [] ->
                    []

                first :: rest ->
                    if first == id then
                        []

                    else
                        first :: before rest
    in
    if id == all || id == state.selection then
        initial

    else if List.member id order then
        State id (List.filter ((/=) id) state.hidden) (before order)

    else
        state


isHidden : String -> State -> Bool
isHidden id state =
    List.member id state.hidden || List.member id state.peeled


toggle : String -> State -> State
toggle id state =
    let
        hidden =
            if isHidden id state then
                List.filter ((/=) id) state.hidden

            else
                id :: state.hidden
    in
    if id == state.selection then
        { initial | hidden = hidden }

    else
        { state | hidden = hidden, peeled = List.filter ((/=) id) state.peeled }


isolated : List String -> State -> Bool
isolated ids state =
    state.selection /= all && List.isEmpty state.peeled && List.all (\id -> id == state.selection || List.member id state.hidden) ids


isolate : List String -> State -> State
isolate ids state =
    if state.selection == all then
        state

    else if isolated ids state then
        { state | hidden = [] }

    else
        { state | hidden = List.filter ((/=) state.selection) ids, peeled = [] }


type alias Panel part msg =
    { dial : Bool
    , parts : List part
    , state : State
    , select : String -> msg
    , hide : String -> msg
    , isolate : msg
    , isolated : Bool
    , opens : part -> Bool
    , more : part -> Html msg
    , description : part -> String
    , content : part -> Html msg
    , caption : String
    , crown : Html msg
    }


panel : Panel { part | id : String, name : String, icon : String } msg -> Html msg
panel options =
    let
        state =
            options.state

        details part =
            div [ class "details" ]
                [ div [ class "caption selection" ] [ h2 [] [ text part.name ], tool "X" "Clear selection" (options.select all) ]
                , div [ class "desc" ] [ text (options.description part) ]
                , options.content part
                , div [ class "actions" ]
                    [ btn "outline"
                        options.isolate
                        (if options.opens part && not options.isolated then
                            "Open barrel"

                         else
                            "Toggle isolation"
                        )
                        [ icon "Scan"
                        , text
                            (if options.isolated then
                                "Show all"

                             else if options.opens part then
                                "Open"

                             else
                                "Isolate"
                            )
                        ]
                    , options.more part
                    ]
                ]
    in
    aside []
        [ view options.dial state options.select options.hide options.parts
        , case List.filter (\part -> part.id == state.selection) options.parts |> List.head of
            Just part ->
                details part

            Nothing ->
                div [ class "details" ] [ node "details" [ class "crown-collapse" ] [ node "summary" [ class "caption" ] [ text options.caption ], options.crown ] ]
        ]


view : Bool -> State -> (String -> msg) -> (String -> msg) -> List { a | id : String, icon : String, name : String } -> Html msg
view dial state pick hide parts =
    let
        reset =
            pick all

        row id glyph name =
            let
                hidden =
                    isHidden id state

                label =
                    if name == "Dial" || name == "Escapement" then
                        "Select " ++ name

                    else
                        name
            in
            div [ classList [ ( "row", True ), ( "hidden", hidden ), ( "active", state.selection == id ) ] ]
                [ btn "part" (pick id) label [ icon glyph, text name ]
                , if id == all then
                    text ""

                  else if hidden then
                    tool "EyeOff" ("Show " ++ name) (hide id)

                  else
                    tool "Eye" ("Hide " ++ name) (hide id)
                ]
    in
    div [ class "list" ]
        (div [ class "caption" ]
            [ text
                (if dial then
                    "LAYERS · FRONT TO BACK"

                 else
                    "LAYERS · BACK TO FRONT"
                )
            , tool "RotateCcw" "Show all layers" reset
            ]
            :: row all "Boxes" "Full movement"
            :: List.map (\part -> row part.id part.icon part.name) parts
        )
