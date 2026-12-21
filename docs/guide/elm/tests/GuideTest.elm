module GuideTest exposing (tests)

import Expect
import Json.Decode as D
import Json.Encode as E
import Length
import LineEditor
import Peek
import Test exposing (Test, describe, test)


tests : Test
tests =
    describe "Offline guide"
        [ test "canonical decimal up to the unsigned limit" <|
            \_ ->
                Expect.equal [ Ok "0", Ok "123", Ok "18446744073709551615" ]
                    (List.map Length.parse [ "000", "00123", "18446744073709551615" ])
        , test "invalid decimal never reaches Wasm" <|
            \_ -> List.map Length.parse [ "18446744073709551616", "1.5", "1e9", "", "-1" ] |> List.filterMap Result.toMaybe |> Expect.equal []
        , test "invalid byte arrays fail at the port" <|
            \_ -> D.decodeString Length.decoder """{"value":"1","bytes":[256],"weights":["0"],"leb":[1],"fixed":[1,0,0,0,0,0,0,0]}""" |> Result.toMaybe |> Expect.equal Nothing
        , test "feed split escape and insert in the middle" <|
            \_ ->
                let
                    editor : LineEditor.Editor
                    editor =
                        LineEditor.init { limit = 21, historyLimit = 10 }

                    ( next, _ ) =
                        LineEditor.feed "31\u{001B}[" editor

                    ( moved, _ ) =
                        LineEditor.feed "D" next

                    pasted : LineEditor.Editor
                    pasted =
                        LineEditor.paste "0" moved
                in
                Expect.equal ( { row = 1, column = 0 }, [ "301" ] )
                    ( LineEditor.position { prefix = 8, columns = 10 } pasted, Tuple.second (LineEditor.feed "\u{000D}" pasted) )
        , test "editing the sample invalidates an old peek response" <|
            \_ ->
                let
                    ( running, _ ) =
                        Peek.request Peek.init

                    ( changed, _ ) =
                        Peek.update (Peek.Note "draft") running
                in
                Expect.equal changed (Tuple.first (Peek.update (Peek.Reply E.null) changed))
        ]
