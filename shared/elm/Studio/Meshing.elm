module Studio.Meshing exposing (Msg(..), State, Study, advance, initial, layout, next, overlay, panel, picker, scrubber, tools, update)

import Dict exposing (Dict)
import Html exposing (Html, button, div, span, text)
import Html.Attributes as A exposing (class, title)
import Html.Events exposing (onClick, onInput)
import Studio.Picker as Picker
import Studio.Ui exposing (spec, toggleTool, tool, toolbar)
import Svg
import Svg.Attributes as S
import Svg.Lazy as Lazy


type alias Study pair =
    { name : String, left : String, right : String, pair : pair, wheel : Int, pinion : Int }


type alias State pair world =
    { study : Study pair, world : world, cycles : Float, zoom : Float, tilted : Bool, guides : Bool, fit : Bool, points : Dict Int ( Float, Float ), playing : Bool, width : Float, height : Float }


type Msg pair
    = Choose (Study pair)
    | ToggleGuides
    | Tilt
    | Fit
    | Zoom Float
    | Reset
    | Start Int Float Float
    | Move Int Float Float
    | End Int
    | Scrub String
    | Resize { width : Float, height : Float }
    | Tick Float
    | Next
    | Play
    | Drag Float


initial : (pair -> world) -> Study pair -> State pair world
initial world study =
    State study (world study.pair) 0 1 True True False Dict.empty True 900 700


advance : Float -> State pair world -> State pair world
advance delta state =
    if Dict.isEmpty state.points then
        { state | cycles = state.cycles + delta * 0.5 }

    else
        state


next : State pair world -> State pair world
next state =
    { state | cycles = state.cycles + 1 / 12, playing = False }


spread : Dict Int ( Float, Float ) -> Maybe Float
spread points =
    case Dict.values points of
        ( ax, ay ) :: ( bx, by ) :: _ ->
            Just (max 1 (sqrt ((ax - bx) ^ 2 + (ay - by) ^ 2)))

        _ ->
            Nothing


update : (pair -> world) -> Msg pair -> State pair world -> State pair world
update world msg state =
    case msg of
        Choose study ->
            { state | study = study, world = world study.pair, cycles = 0, points = Dict.empty }

        ToggleGuides ->
            { state | guides = not state.guides }

        Tilt ->
            { state | tilted = not state.tilted }

        Fit ->
            { state | fit = not state.fit, zoom = 1 }

        Zoom k ->
            { state | zoom = clamp 0.45 5 (state.zoom * k) }

        Reset ->
            { state | zoom = 1, tilted = True, fit = False, cycles = 0 }

        Start id x y ->
            { state | points = Dict.insert id ( x, y ) state.points }

        Move id x y ->
            case Dict.get id state.points of
                Nothing ->
                    state

                Just ( x0, y0 ) ->
                    let
                        points =
                            Dict.insert id ( x, y ) state.points
                    in
                    case ( spread state.points, spread points ) of
                        ( Just before, Just after ) ->
                            update world (Zoom (after / before)) { state | points = points }

                        _ ->
                            { state | points = points, cycles = state.cycles + (x - x0 + y0 - y) / 160 }

        End id ->
            { state | points = Dict.remove id state.points }

        Resize v ->
            { state | width = v.width, height = v.height }

        Scrub raw ->
            { state | cycles = toFloat (floor state.cycles) + Maybe.withDefault 0 (String.toFloat raw) / 1000, playing = False }

        Tick delta ->
            advance delta state

        Next ->
            next state

        Play ->
            { state | playing = not state.playing }

        Drag delta ->
            { state | cycles = state.cycles + delta / 160, playing = False }


fraction s =
    s.cycles - toFloat (floor s.cycles)


layout v state =
    let
        pair =
            state.study

        a =
            toFloat pair.wheel / 2

        b =
            toFloat pair.pinion / 2

        w =
            v.width

        h =
            v.height

        available =
            max 150
                (h
                    - (if w < 600 then
                        213

                       else
                        200
                      )
                )

        unit =
            state.zoom
                * (if state.fit then
                    min ((w - 68) / (2 * (a + b) + 4)) (available / (2 * max a b + 3))

                   else
                    min (w / 21) (available / 13.4)
                  )

        origin =
            if state.fit then
                (a - b) * unit

            else
                clamp -1.1 1.1 ((a - b) / 5) * unit

        tilt =
            if state.tilted then
                -0.32

            else
                0
    in
    { unit = unit
    , tilt = tilt
    , x = w / 2 + origin
    , y =
        h
            / 2
            - (if w < 600 then
                41

               else
                16
              )
    , left = a
    , right = b
    }



-- In pitch coordinates the contact locus is a pair of rolling-circle arcs.


contact roller travel =
    let
        a =
            travel / roller
    in
    ( roller
        * (1 - cos a)
        * (if travel < 0 then
            -1

           else
            1
          )
    , roller * sin a
    )


locus roller mateRoller travel =
    contact
        (if travel < 0 then
            mateRoller

         else
            roller
        )
        travel



-- The contact path only changes when the projection or tooth profiles change.


trace cx cy sx sy roll roller mateRoll mateRoller =
    let
        point i =
            let
                ( x, y ) =
                    locus roller mateRoller (-mateRoll + toFloat i / 60 * (roll + mateRoll))
            in
            String.fromFloat (cx + x * sx) ++ "," ++ String.fromFloat (cy - y * sy)
    in
    Svg.polyline [ S.points (String.join " " (List.map point (List.range 0 60))), S.fill "none", S.stroke "#73ebc7", S.strokeWidth "2.2" ] []


overlay v state geometry =
    if state.guides then
        guides v (layout v state) (fraction state) geometry

    else
        text ""


guides v s phase geometry =
    let
        d =
            geometry.input

        mate =
            geometry.output

        str =
            String.fromFloat

        vertical =
            s.unit * cos s.tilt

        toX x =
            str (s.x + x * s.unit)

        toY y =
            str (s.y - y * vertical)

        dot t =
            let
                ( x, y ) =
                    locus d.roller mate.roller t
            in
            Svg.circle [ S.cx (toX x), S.cy (toY y), S.r "5", S.fill "#7affdb", S.stroke "#143a34", S.strokeWidth "2" ] []

        ringAt x r =
            Svg.ellipse
                [ S.cx (toX x)
                , S.cy (toY 0)
                , S.rx (str (s.unit * r))
                , S.ry (str (vertical * r))
                , S.fill "none"
                , S.stroke "#f5f8ff"
                , S.strokeDasharray "6 5"
                , S.strokeWidth "1.25"
                , S.opacity "0.88"
                ]
                []

        contacts =
            if geometry.locking then
                []

            else
                Lazy.lazy8 trace s.x s.y s.unit vertical d.roll d.roller mate.roll mate.roller
                    :: (List.map (\t -> (phase + t) * pi) [ -1, 0 ] |> List.filter (\t -> t >= -mate.roll && t <= d.roll) |> List.map dot)
    in
    div [ class "mesh-lines" ]
        [ Svg.svg [ S.class "trace", S.viewBox ("0 0 " ++ str v.width ++ " " ++ str v.height) ]
            ([ ringAt -s.left s.left
             , ringAt s.right s.right
             , Svg.circle [ S.cx (toX 0), S.cy (toY 0), S.r "3", S.fill "#fff" ] []
             ]
                ++ contacts
            )
        , div [ class "mesh-legend" ]
            [ span [] [ text "Pitch circles" ]
            , span []
                [ text
                    (if geometry.locking then
                        "Locking flank"

                     else
                        "Contact path"
                    )
                ]
            ]
        ]


picker : List (Study pair) -> Study pair -> Html (Msg pair)
picker studies current =
    let
        item study =
            ( study.name, study.name ++ " · " ++ String.fromInt study.wheel ++ ":" ++ String.fromInt study.pinion )

        pick name =
            List.filter (\study -> study.name == name) studies |> List.head |> Maybe.withDefault current |> Choose
    in
    Picker.view "Gear pair" pick current.name [ ( "", List.map item studies ) ]


scrubber : State pair world -> Html (Msg pair)
scrubber state =
    div [ class "scrubber" ]
        [ Html.input
            [ A.type_ "range"
            , A.min "0"
            , A.max "999"
            , A.step "1"
            , A.value (String.fromInt (floor (fraction state * 1000)))
            , A.attribute "aria-label" "Tooth phase"
            , onInput Scrub
            ]
            []
        , span [] [ text (String.fromInt (floor (fraction state * 100)) ++ "%") ]
        ]


panel studies study geometry moduleMm note =
    let
        n =
            String.fromInt

        fmt x =
            String.fromFloat (toFloat (round (x * 1000)) / 1000)

        d =
            geometry.input

        mate =
            geometry.output

        row option =
            button
                [ class
                    ("pair"
                        ++ (if option == study then
                                " chosen"

                            else
                                ""
                           )
                    )
                , title (option.left ++ " → " ++ option.right)
                , onClick (Choose option)
                ]
                [ text option.name, span [] [ text (n option.wheel ++ " : " ++ n option.pinion) ] ]
    in
    Html.aside [ class "pair-panel", A.attribute "aria-label" "Gear meshing" ]
        [ div [ class "list" ] (div [ class "caption" ] [ text "GEAR PAIRS", span [] [ text "TEETH" ] ] :: List.map row studies)
        , div [ class "details" ]
            [ div [ class "caption" ] [ text "MODEL GEOMETRY" ]
            , spec "Output / input" (fmt (toFloat study.wheel / toFloat study.pinion) ++ "×")
            , spec "Module" (fmt moduleMm ++ " mm")
            , spec "Axle spacing" (fmt (moduleMm * (d.pitch + mate.pitch)) ++ " mm")
            , if geometry.locking then
                spec "Profile" "Asymmetric"

              else
                spec "Root clearance" (fmt (moduleMm * (d.pitch - d.root - mate.tip + mate.pitch) * 1000) ++ " µm")
            , if geometry.locking then
                spec "Pinion relief" "5%"

              else
                spec "Contact ratio" (fmt ((d.roll + mate.roll) / pi))
            , div [ class "mesh-note" ] [ text note ]
            ]
        ]


tools : Bool -> msg -> (Msg pair -> msg) -> State pair world -> Html msg
tools focus toggle wrap state =
    toolbar focus
        toggle
        (wrap << Zoom)
        [ toggleTool "GearPair" "Fit pair" state.fit (wrap Fit)
        , tool "FlipVertical2" "Toggle tilt" (wrap Tilt)
        , toggleTool "Eye" "Pitch guides" state.guides (wrap ToggleGuides)
        , tool "RotateCcw" "Reset view" (wrap Reset)
        ]
