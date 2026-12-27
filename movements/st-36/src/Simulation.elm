module Simulation exposing (advance, animating, elapsed, pose, running, sync, wound)

import Acoustics
import Balance
import Bench
import Crown
import Drive
import Lever
import Session exposing (Model)
import Studio.Exploded as Exploded
import Studio.Inspection as Inspection
import Studio.Navigation as Navigation
import Time
import Workspace exposing (assembly, operable)


running : Model -> Bool
running m =
    if m.state.page == Navigation.Meshing then
        m.mesh.playing

    else if m.state.page == Navigation.Escapement then
        m.bench.playing

    else
        (assembly m.state || m.state.page == Navigation.Exploded Exploded.Stack) && m.playing && Balance.moving m.reserve m.balance


elapsed m =
    Drive.elapsed (Balance.sample m.balance)


sync now m =
    if m.speed == 1 && m.playing && m.reserve > 0 && not m.balance.held && m.crown.linked then
        { m | crown = Crown.synchronize m.zone now (elapsed m) m.crown }

    else
        m



-- Reserve already in the spring, without strokes still being played out.


wound m =
    Tuple.second (Crown.preview m.crown m.reserve)


animating m =
    (running m || (operable m.state && Crown.moving m.crown)) && not m.notes


pose : Model -> Drive.Frame
pose m =
    let
        ( control, available ) =
            Crown.preview m.crown m.reserve
    in
    Drive.frame control
        available
        (if m.state.page == Navigation.Escapement then
            Bench.sample m.bench

         else if Navigation.inspection m.state.page && m.state.control == Inspection.Cycle then
            Lever.study m.state.cycle

         else
            Balance.sample m.balance
        )


advance : Maybe Time.Posix -> Float -> Float -> Model -> Model
advance now dt seconds m =
    let
        ( balance, reserve ) =
            Balance.advance seconds m.reserve m.balance

        crown =
            Crown.advance (dt / 1000) m.crown

        moved =
            { m
                | balance = balance
                , sound = Acoustics.advance (dt / 1000) (reserve > 0) m.balance balance m.sound
                , reserve = reserve
                , crown =
                    if reserve <= 0 then
                        Crown.unlink crown

                    else
                        crown
                , lastFrame = now
            }

        next =
            case now of
                Just stamp ->
                    sync stamp moved

                Nothing ->
                    moved
    in
    next
