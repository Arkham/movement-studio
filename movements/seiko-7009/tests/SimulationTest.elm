module SimulationTest exposing (suite)

import Crown
import Expect
import Inspection
import Mesh
import Profile
import Session
import Simulation
import Test exposing (Test, test)
import Time
import Viewport
import Winding


suite : Test
suite =
    test "CAD and meshing leave the hidden rotor and camera still while the CAD crown animates" <|
        \_ ->
            let
                model =
                    Session.init Profile.reference

                v =
                    Viewport.side False model.viewport

                viewport =
                    { v | rotor = Winding.spin 15 v.rotor }

                cad =
                    { model | inspection = Session.CadView Inspection.initial, viewport = viewport, lastFrame = Just (Time.millisToPosix 0) }

                teeth =
                    { cad | inspection = Session.Teeth (Mesh.initial model.profile), playing = False }

                pulled =
                    { cad | viewport = { viewport | crown = Crown.update 0 (Crown.Pull Crown.Time) v.crown } }

                after =
                    Simulation.frame (Time.millisToPosix 50) pulled
            in
            Expect.all
                [ \_ -> Expect.equal False (Simulation.wantsFrames cad)
                , \_ -> Expect.equal False (Simulation.wantsFrames teeth)
                , \_ -> Expect.equal viewport (Simulation.frame (Time.millisToPosix 50) teeth).viewport
                , \_ -> Expect.equal True (Simulation.wantsFrames pulled)
                , \_ -> Expect.lessThan pulled.viewport.crown.snap after.viewport.crown.snap
                , \_ -> Expect.equal viewport.rotor after.viewport.rotor
                , \_ -> Expect.equal viewport.aim after.viewport.aim
                , \_ -> Expect.equal model.physics after.physics
                ]
                ()
