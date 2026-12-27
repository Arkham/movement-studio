module Watch.Assembly exposing (Part, encode)

import Cad.Solid as Cad exposing (Solid)
import Json.Encode as E


type alias Part =
    { id : String, name : String, solid : Solid }


encode : List ( String, E.Value ) -> { a | id : String, name : String, solid : Solid } -> E.Value
encode fields part =
    E.object
        (fields
            ++ [ ( "id", E.string part.id )
               , ( "name", E.string part.name )
               , ( "solid", Cad.encodeSolid part.solid )
               ]
        )
