module Length exposing (Report, compareView, decoder, hex, parse, view)

import Html exposing (Html, b, button, code, div, h2, output, p, section, small, span, table, tbody, td, text, th, thead, tr)
import Html.Attributes exposing (attribute, class, classList, id)
import Html.Events exposing (onClick)
import Json.Decode as D exposing (Decoder)


type alias Report =
    { value : String
    , bytes : List Int
    , weights : List String
    , leb : List Int
    , fixed : List Int
    }


parse : String -> Result String String
parse raw =
    if String.isEmpty raw || String.length raw > 20 || not (String.all Char.isDigit raw) then
        Err "Enter 1–20 decimal digits within the range above. Results still show the last valid length."

    else
        canonical raw


canonical : String -> Result String String
canonical raw =
    let
        normalized : String
        normalized =
            String.foldl
                (\c acc ->
                    if acc == "" && c == '0' then
                        ""

                    else
                        String.cons c acc
                )
                ""
                raw
                |> String.reverse

        number : String
        number =
            if normalized == "" then
                "0"

            else
                normalized
    in
    if String.length number == 20 && number > "18446744073709551615" then
        Err "This number exceeds the unsigned 64-bit limit. Results still show the last valid length."

    else
        Ok number


decimal : Decoder String
decimal =
    D.string
        |> D.andThen
            (\s ->
                case parse s of
                    Ok n ->
                        D.succeed n

                    Err problem ->
                        D.fail problem
            )


bytesDecoder : Decoder (List Int)
bytesDecoder =
    D.list
        (D.int
            |> D.andThen
                (\n ->
                    if n >= 0 && n < 256 then
                        D.succeed n

                    else
                        D.fail "Expected a byte"
                )
        )


decoder : Decoder Report
decoder =
    D.map5 Report
        (D.field "value" decimal)
        (D.field "bytes" bytesDecoder)
        (D.field "weights" (D.list decimal))
        (D.field "leb" bytesDecoder)
        (D.field "fixed" bytesDecoder)
        |> D.andThen
            (\r ->
                let
                    count : Int
                    count =
                        List.length r.bytes
                in
                if count > 0 && count <= 9 && count == List.length r.weights && List.length r.fixed == 8 && not (List.isEmpty r.leb) && List.length r.leb <= 10 then
                    D.succeed r

                else
                    D.fail "Unexpected encoding width"
            )


digits : Int -> String -> Int -> String
digits width alphabet number =
    if width <= 0 then
        ""

    else
        let
            base : Int
            base =
                String.length alphabet

            digit : Int
            digit =
                modBy base number
        in
        digits (width - 1) alphabet (number // base) ++ String.slice digit (digit + 1) alphabet


hex : List Int -> String
hex bytes =
    String.join " " (List.map (digits 2 "0123456789ABCDEF") bytes)


view : (Int -> msg) -> Int -> Report -> Html msg
view pick selected report =
    let
        count : Int
        count =
            List.length report.bytes

        header : Bool
        header =
            count > 1

        byte : Int
        byte =
            List.drop selected report.bytes |> List.head |> Maybe.withDefault 0

        role : String
        role =
            if selected > 0 then
                "Payload"

            else if header then
                "Header"

            else
                "Immediate"

        explain : String
        explain =
            if selected > 0 then
                "0x" ++ hex [ byte ] ++ " = " ++ String.fromInt byte ++ ". Shift left by " ++ String.fromInt ((selected - 1) * 8) ++ " bits to add " ++ (List.drop selected report.weights |> List.head |> Maybe.withDefault "0") ++ " to the decoded length."

            else if header then
                "0x" ++ hex [ byte ] ++ " sets the high bit. The low five bits give the payload size (" ++ String.fromInt (modBy 32 byte) ++ " B). Read the least significant byte first."

            else
                "The high bit is clear. This byte holds the entire value, " ++ report.value ++ "."

        tile : Int -> Int -> Html msg
        tile index n =
            button
                [ classList [ ( "prefix", header && index == 0 ) ]
                , attribute "aria-pressed"
                    (if index == selected then
                        "true"

                     else
                        "false"
                    )
                , attribute "aria-label" ("Byte " ++ String.fromInt index ++ ", hex " ++ hex [ n ])
                , onClick (pick index)
                ]
                [ small [] [ text ("+" ++ String.fromInt index) ], text (hex [ n ]) ]
    in
    div [ class "wire" ]
        [ div [ class "row" ]
            [ h2 [] [ text "BLIP bytes" ]
            , span [ id "count" ]
                [ text
                    (String.fromInt count
                        ++ (if count == 1 then
                                " byte"

                            else
                                " bytes"
                           )
                    )
                ]
            ]
        , div [ id "tiles", attribute "aria-label" "Bytes in wire order" ] (List.indexedMap tile report.bytes)
        , div [ id "detail" ] [ b [ id "role" ] [ text ("Byte " ++ String.fromInt selected ++ " · " ++ role) ], code [ id "bits" ] [ text (digits 8 "01" byte) ], p [ id "explain" ] [ text explain ] ]
        , div [ class "decoded", attribute "aria-live" "polite" ] [ span [ id "match", class "label" ] [ text "Round trip verified" ], output [ id "decoded" ] [ text report.value ] ]
        ]


compareView : Report -> Html msg
compareView report =
    let
        rows : List ( String, List Int )
        rows =
            [ ( "BLIP", report.bytes ), ( "ULEB128", report.leb ), ( "Fixed u64", report.fixed ) ]

        best : Int
        best =
            List.map (Tuple.second >> List.length) rows |> List.minimum |> Maybe.withDefault 0

        winners : List String
        winners =
            List.filter (\( _, bytes ) -> List.length bytes == best) rows |> List.map Tuple.first

        verdict : String
        verdict =
            case winners of
                [ one ] ->
                    one ++ " wins"

                [ one, two ] ->
                    one ++ " and " ++ two ++ " tie"

                _ ->
                    "All three tie"

        row : ( String, List Int ) -> Html msg
        row ( name, bytes ) =
            tr [ classList [ ( "win", List.length bytes == best ) ] ]
                [ th [ attribute "scope" "row" ] [ text name ], td [] [ text (hex bytes) ], td [] [ text (String.fromInt (List.length bytes) ++ " B") ] ]
    in
    section [ id "compare" ]
        [ h2 [] [ text "Same number, three encodings" ]
        , p [ id "verdict", attribute "aria-live" "polite" ]
            [ text (verdict ++ " at " ++ String.fromInt best)
            , text
                (if best == 1 then
                    " byte for "

                 else
                    " bytes for "
                )
            , text (report.value ++ ".")
            ]
        , table [] [ thead [] [ tr [] (List.map (\s -> th [] [ text s ]) [ "Encoding", "Hex bytes in order", "Size" ]) ], tbody [] (List.map row rows) ]
        ]
