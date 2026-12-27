module References exposing (assembled, pairs)

import Studio.Overlay exposing (Pair, Source(..))


gallery =
    Link "HengChrono" "https://hengchrono.com/product/st3600-movement/"


video time =
    Link "Teardown frame" ("https://www.youtube.com/watch?v=BPPZxUGQjVA&t=" ++ time ++ "s")


drawing =
    "https://static.wixstatic.com/media/8f14cb_5cd90644b12047168853959487d68bfd~mv2.jpg"


assembled =
    Pair "Bridges" "Assembled back" "Follow the curved train bridge past the centre jewel to the single-screw escape bridge." gallery


pairs =
    [ assembled
    , Pair "Cased" "Cased movement" "Compare the four striped bridges, click nose and radial brushing with an independent specimen." (Link "KeepTheTime" "https://calibercorner.com/seagull-caliber-ty3600/")
    , Pair "BarrelBridge" "Bare barrel bridge" "Check the opposing scallops, recessed wheel seats and winding-pinion window with the ratchet and crown wheel lifted." (Link "ST36 teardown · 59:03" "https://www.youtube.com/watch?v=rxVhJmZDFO8&t=3543s")
    , Pair "Train" "Wheel train" "Follow the spokes of the centre wheel down through the going train." (video "968")
    , Pair "Plate" "Pallet bridge" "Check the two fasteners and the opening around the roller." (video "512")
    , Pair "Works" "Dial-side works" "Compare the plain plate, setting jumper and three holes in the minute wheel." gallery
    , Pair "Keyless" "Keyless works" "Locate the sliding pinion and winding pinion on the stem." (video "1250")
    , Pair "Shock" "Balance shock setting" "Check the split tips, heel and waist over the cap jewel." gallery
    , Pair "Plan" "ST36 drawing" "The dial plan registers the mainplate, dial feet and small seconds 10.25 mm left of centre. Dimensions are in millimetres." (Link "Sea-Gull drawing" drawing)
    , Pair "PlateBack" "Mainplate · back" "Check the barrel land, the stepped train pocket and the offset dial-foot clamp in its counterbore." (Link "ST36 teardown · 1:00:30" "https://www.youtube.com/watch?v=rxVhJmZDFO8&t=3630s")
    , Pair "PlateDial" "Mainplate · dial" "Follow the countersunk bridge holes and the raised centres of the four wheel recesses. The setting lever is still fitted." (Link "ST36 teardown · 33:10" "https://www.youtube.com/watch?v=rxVhJmZDFO8&t=1990s")
    , Pair "ForkBridge" "Pallet bridge · detail" "Both screws are out. Compare the isolated bridge with the jewel nose, locating holes and diagonal roller opening in the photograph." (Link "ST36 teardown · 46:50" "https://www.youtube.com/watch?v=rxVhJmZDFO8&t=2810s")
    ]
