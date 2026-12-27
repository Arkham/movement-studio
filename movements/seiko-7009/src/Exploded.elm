module Exploded exposing (Mode(..), Msg(..), State, badges, controls, frame, hint, initial, reference, select, sequence, start, switch, update, view)

import Catalogue
import Disassembly
import Geometry exposing (vec)
import Html exposing (Html, button, div, text)
import Html.Attributes exposing (class)
import Html.Events exposing (onClick)
import Json.Encode as E
import Studio.Exploded as Studio
import Studio.Format exposing (two)
import Watch.Disassembly as Plan


type Mode
    = Stack
    | Tray
    | Sequence Disassembly.Step


type alias State =
    { mode : Mode, amount : Float, diagram : Bool, hover : Int }


type Msg
    = Choose Mode
    | Separate Float
    | Style Bool
    | Over Int
    | Source Int


initial =
    State Stack 0.88 False 0


sequence mode =
    case mode of
        Sequence step ->
            Just step

        _ ->
            Nothing


start mode =
    case mode of
        Sequence _ ->
            mode

        _ ->
            Plan.at 1 Disassembly.plan |> Maybe.map Sequence |> Maybe.withDefault Stack


reference mode =
    sequence mode |> Maybe.map (.first >> .number) |> Maybe.withDefault 0


select mode n =
    Disassembly.find n |> Maybe.map Sequence |> Maybe.withDefault mode


update event s =
    case event of
        Choose mode ->
            { s | mode = mode, hover = 0 }

        Separate amount ->
            { s | amount = clamp 0 1 amount }

        Style diagram ->
            { s | diagram = diagram }

        Over n ->
            { s | hover = n }

        Source _ ->
            s


trayParts =
    E.list
        (\entry ->
            E.object
                [ ( "key", E.string (String.fromInt entry.number) )
                , ( "dial", E.bool (Catalogue.dialSide entry.number) )
                , ( "screw", E.bool (String.startsWith "012 " entry.code) )
                ]
        )
        Catalogue.entries


frame v s =
    let
        g =
            v.spread

        -- Keep fine adjustment near assembly, then open up the stack.
        extra =
            if s.mode == Stack then
                max 0 ((g - 0.6) / 0.4) ^ 2

            else
                0

        unit =
            case s.mode of
                Stack ->
                    let
                        margin =
                            if v.width < 600 then
                                22

                            else
                                105

                        dock =
                            if v.width < 600 then
                                226 - 12 * extra

                            else
                                248 - 14 * extra
                    in
                    v.zoom
                        * max 5
                            (min ((v.width - margin) / (24 + 19 * g + 17 * extra))
                                ((v.height - min (v.height * 0.6) dock) / (20 + 17 * g + 22 * extra))
                            )

                Tray ->
                    1

                Sequence _ ->
                    let
                        ( w, h ) =
                            if v.width < v.height then
                                ( v.width, v.height / 2 )

                            else
                                ( v.width / 2, v.height )
                    in
                    v.zoom * max 1 (min (w / 28) ((h - 32) / 24))

        fields =
            case s.mode of
                Stack ->
                    [ ( "stack", E.bool True ) ]

                Tray ->
                    [ ( "tray", trayParts ) ]

                Sequence step ->
                    [ ( "target", E.string (String.fromInt step.first.number) )
                    , ( "layout", E.object (List.map (\n -> ( String.fromInt n, E.float 0 )) (Disassembly.remaining step)) )
                    , ( "split", E.bool True )
                    ]
    in
    [ ( "rotation", vec [ v.x, v.y, 0 ] )
    , ( "position", vec [ v.pan.x / unit, (v.pan.y - 9 + 30 * extra) / unit, 0 ] )
    , ( "width", E.float (v.width / unit) )
    , ( "height", E.float (v.height / unit) )
    , ( "spacing"
      , E.float
            (if s.mode == Stack then
                g + extra

             else
                0
            )
      )
    , ( "hidden", E.list E.string [] )
    , ( "diagram", E.bool s.diagram )
    ]
        ++ fields


modes mode =
    { active =
        case mode of
            Stack ->
                Studio.Stack

            Tray ->
                Studio.Tray

            Sequence _ ->
                Studio.Sequence
    , stack = Choose Stack
    , tray = Choose Tray
    , sequence = Choose (start mode)
    }


switch mode =
    Studio.switch (modes mode)


trayItems =
    let
        label entry =
            case Catalogue.partNumber entry of
                Just code ->
                    entry.name ++ " · Part no. " ++ code

                Nothing ->
                    entry.name
    in
    List.map (\entry -> { number = entry.number, name = label entry }) Catalogue.entries


badges =
    Studio.badges Over (select Tray >> Choose) trayItems


hint s =
    Studio.hint s.hover trayItems


view : State -> Html Msg
view s =
    let
        current =
            sequence s.mode

        ( info, details ) =
            case current of
                Just step ->
                    let
                        item =
                            step.first

                        side =
                            if Catalogue.dialSide item.number then
                                "Dial side"

                            else
                                "Bridge side"
                    in
                    ( Studio.study (side ++ " · Fig. " ++ String.fromInt item.number)
                        "Compare the isolated part with its highlighted position. Earlier figures are lifted away."
                    , div [ class "details" ]
                        [ div [ class "caption" ] [ text item.name ]
                        , if item.code == "" then
                            text ""

                          else
                            div [ class "desc" ] [ text ("Part no. " ++ item.code) ]
                        , button [ class "outline", onClick (Source (Catalogue.page item.number)) ] [ text "View in service manual" ]
                        ]
                    )

                Nothing ->
                    ( text "", text "" )
    in
    Studio.panel
        { modes = modes s.mode
        , steps = Disassembly.plan
        , current = Maybe.map (.first >> .number) current
        , reference = \step -> two step.first.number
        , inspect = select s.mode >> Choose
        , metal = not s.diagram
        , finish = not >> Style
        }
        info
        details


controls s =
    Studio.separation (round (100 * s.amount)) (\n -> Separate (toFloat n / 100))
