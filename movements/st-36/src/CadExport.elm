port module CadExport exposing (main)

import Assembly
import Json.Encode as E
import Watch.Assembly


port output : E.Value -> Cmd msg


encode group p =
    Watch.Assembly.encode
        [ ( "turnings", E.list (\( ( x, y ), inner, outer ) -> E.list E.float [ x, y, inner, outer ]) (Assembly.turnings p.id) )
        , ( "level", E.int (Assembly.explodedLevel p.id) )
        , ( "group", E.string group )
        ]
        p


main : Program () () Never
main =
    Platform.worker { init = \_ -> ( (), output (E.list identity (List.concatMap (\( group, items ) -> List.map (encode group) items) Assembly.sections)) ), update = \msg _ -> never msg, subscriptions = \_ -> Sub.none }
