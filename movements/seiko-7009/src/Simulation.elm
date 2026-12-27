module Simulation exposing (frame, refresh, setBench, sync, wantsFrames, withViewport)

import Acoustics
import Bench
import Crown
import Dynamics
import Manual
import Session exposing (Inspection(..), Model, Msg(..), elapsed, exploded, guided, tray)
import Studio.Meshing as Meshing
import Studio.Shell as Shell
import Task
import Time
import Viewport
import Winding


refresh =
    Task.perform identity (Task.map2 Clock Time.here Time.now)


sync m =
    let
        v =
            m.viewport
    in
    if m.speed == 1 && m.playing && not (guided m || tray m) then
        { m | viewport = { v | crown = Crown.synchronize m.zone m.now m.profile.rate (elapsed m) v.crown } }

    else
        m


setBench state m =
    { m | inspection = Regulator state, physics = state.physics, playing = m.playing && not state.physics.stalled }


withViewport v m =
    let
        gained =
            Winding.harvested m.viewport.rotor v.rotor

        wound =
            Dynamics.wind gained m.physics

        -- Shaking a stopped watch winds it and sets the balance swinging.
        restarted =
            wound.stalled && wound.reserve > 0

        charged =
            if restarted then
                Dynamics.nudge wound

            else
                wound

        next =
            { m | viewport = v, physics = charged, playing = m.playing || restarted }
    in
    if gained == 0 then
        { m | viewport = v }

    else
        case m.inspection of
            Regulator state ->
                { next | inspection = Regulator { state | physics = charged } }

            _ ->
                next


frame : Time.Posix -> Model -> Model
frame stamp m =
    let
        dt =
            Shell.deltaMs m.lastFrame stamp / 1000
    in
    advance dt { m | now = stamp, lastFrame = Just stamp } |> sync


advance dt m =
    let
        delta =
            if m.playing then
                dt * m.speed

            else
                0

        next =
            case m.inspection of
                Assembly _ ->
                    withViewport (Viewport.advance dt (exploded m) m.viewport) m

                Regulator _ ->
                    withViewport (Viewport.advance dt False m.viewport) m

                _ ->
                    m
    in
    case next.inspection of
        Teeth mesh ->
            { next | inspection = Teeth (Meshing.advance delta mesh) }

        Regulator state ->
            let
                new =
                    Bench.advance m.profile.rate delta state
            in
            setBench new { next | sound = Acoustics.advance dt state.physics new.physics m.sound }

        Overlays _ ->
            next

        CadView _ ->
            let
                v =
                    m.viewport
            in
            { m | viewport = { v | crown = Crown.advance dt v.crown } }

        Assembly _ ->
            if guided m then
                next

            else
                let
                    physics =
                        Dynamics.advance m.profile.rate delta next.physics
                in
                { next | physics = physics, playing = next.playing && not physics.stalled, sound = Acoustics.advance dt next.physics physics m.sound }


{-| The CAD view runs no physics; it only animates the crown, so playback
alone must not drive a frame loop there.
-}
wantsFrames m =
    if Manual.isOpen m.manual && not (Manual.pinned m.manual) then
        False

    else
        case m.inspection of
            Overlays _ ->
                False

            CadView _ ->
                Crown.moving m.viewport.crown

            Teeth _ ->
                m.playing

            _ ->
                not (tray m) && ((m.playing && not (guided m)) || Viewport.animated (exploded m) m.viewport)
