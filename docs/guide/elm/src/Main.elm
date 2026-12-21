port module Main exposing (main)

import Browser
import Html exposing (Html, b, button, code, div, form, input, label, p, section, span, text)
import Html.Attributes exposing (attribute, class, for, id, type_, value)
import Html.Events exposing (onClick, onInput, onSubmit)
import Json.Decode as D
import Json.Encode as E
import Length
import LineEditor
import Peek


port send : E.Value -> Cmd msg


port receive : (D.Value -> msg) -> Sub msg


type State
    = Ready
    | Waiting Int String
    | Invalid String
    | Broken D.Error


type alias Model =
    { draft : String
    , report : Maybe Length.Report
    , columns : Int
    , selected : Int
    , state : State
    , serial : Int
    , editor : LineEditor.Editor
    , terminal : Terminal
    , peek : Peek.Model
    }


type Terminal
    = Active
    | Overflow
    | Missing


type Msg
    = Draft String
    | Submit
    | Choose String
    | Pick Int
    | Incoming D.Value
    | Archive Peek.Action


initial : String
initial =
    "9007199254740993"


empty : LineEditor.Editor
empty =
    LineEditor.init { limit = 21, historyLimit = 10 }


init : () -> ( Model, Cmd Msg )
init () =
    let
        ( archive, command ) =
            Peek.request Peek.init

        ( model, inspect ) =
            run initial
                { draft = initial
                , report = Nothing
                , columns = 32
                , selected = 0
                , state = Ready
                , serial = 0
                , editor = empty
                , terminal = Active
                , peek = archive
                }
    in
    ( model, Cmd.batch [ inspect, effect command ] )


effect : Maybe E.Value -> Cmd Msg
effect cmd =
    case cmd of
        Nothing ->
            Cmd.none

        Just payload ->
            send payload


run : String -> Model -> ( Model, Cmd Msg )
run raw m =
    case Length.parse raw of
        Err problem ->
            ( { m | state = Invalid problem }, Cmd.none )

        Ok n ->
            let
                next : Int
                next =
                    m.serial + 1
            in
            ( { m | state = Waiting next n, draft = raw, serial = next }
            , send (E.object [ ( "kind", E.string "length" ), ( "id", E.int next ), ( "value", E.string n ) ])
            )


changeArchive : Peek.Action -> Model -> ( Model, Cmd Msg )
changeArchive action m =
    let
        ( archive, command ) =
            Peek.update action m.peek
    in
    ( { m | peek = archive }, effect command )


rejectInput : Model -> ( Model, Cmd Msg )
rejectInput m =
    ( { m | editor = empty, state = Invalid "Enter one line of up to 20 digits. Press Enter to clear.", terminal = Overflow }, Cmd.none )


editorInput : Bool -> String -> Model -> ( Model, Cmd Msg )
editorInput paste chunk m =
    if not paste && (chunk == "\u{0003}" || chunk == "\u{0015}") then
        ( { m | terminal = Active, editor = empty, state = Ready }, Cmd.none )

    else if m.terminal == Overflow then
        if not paste && (String.contains "\u{000D}" chunk || String.contains "\n" chunk) then
            ( { m | terminal = Active, editor = empty, state = Ready }, Cmd.none )

        else
            ( m, Cmd.none )

    else if String.length chunk > 64 || not (String.all (\c -> c <= '\u{007F}' && (not paste || (c >= ' ' && c <= '~'))) chunk) then
        rejectInput m

    else
        let
            ( editor, lines ) =
                if paste then
                    ( LineEditor.paste chunk m.editor, [] )

                else
                    LineEditor.feed chunk m.editor

            changed : Model
            changed =
                { m | editor = editor }
        in
        case lines of
            [] ->
                if String.length (LineEditor.snapshot editor).text > 20 then
                    rejectInput m

                else
                    ( changed, Cmd.none )

            [ line ] ->
                run line changed

            _ ->
                rejectInput m


type Event
    = Result Int Length.Report
    | Failure Int String
    | FileResult D.Value
    | Keys Bool String
    | Resize Int
    | Unavailable


event : D.Decoder Event
event =
    D.field "kind" D.string
        |> D.andThen
            (\kind ->
                case kind of
                    "length" ->
                        D.map2 Result (D.field "id" D.int) Length.decoder

                    "error" ->
                        D.map2 Failure (D.field "id" D.int) (D.field "message" D.string)

                    "peek" ->
                        D.map FileResult D.value

                    "keys" ->
                        D.map (Keys False) (D.field "text" D.string)

                    "resize" ->
                        D.map Resize (D.field "columns" D.int)

                    "paste" ->
                        D.map (Keys True) (D.field "text" D.string)

                    "unavailable" ->
                        D.succeed Unavailable

                    _ ->
                        D.fail ("Unexpected guide message " ++ kind)
            )


incoming : D.Value -> Model -> ( Model, Cmd Msg )
incoming payload m =
    case D.decodeValue event payload of
        Err problem ->
            ( { m | state = Broken problem }, Cmd.none )

        Ok (Keys paste chunk) ->
            editorInput paste chunk m

        Ok (Resize columns) ->
            ( { m | columns = max 16 columns }, Cmd.none )

        Ok Unavailable ->
            ( { m | terminal = Missing }, Cmd.none )

        Ok (FileResult data) ->
            changeArchive (Peek.Reply data) m

        Ok (Failure i reason) ->
            case m.state of
                Waiting expected _ ->
                    if expected == i then
                        ( { m | state = Invalid reason }, Cmd.none )

                    else
                        ( m, Cmd.none )

                _ ->
                    ( m, Cmd.none )

        Ok (Result i report) ->
            case m.state of
                Waiting expected n ->
                    if expected /= i then
                        ( m, Cmd.none )

                    else if n /= report.value then
                        ( { m | state = Invalid "Round trip failed." }, Cmd.none )

                    else
                        ( { m | state = Ready, report = Just report, selected = 0, draft = n }, Cmd.none )

                _ ->
                    ( m, Cmd.none )


update : Msg -> Model -> ( Model, Cmd Msg )
update msg m =
    case msg of
        Draft raw ->
            ( { m | draft = raw, state = Ready }, Cmd.none )

        Submit ->
            run m.draft { m | editor = empty, terminal = resetTerminal m.terminal }

        Choose raw ->
            run raw { m | editor = empty, terminal = resetTerminal m.terminal }

        Pick index ->
            ( { m | selected = index }, Cmd.none )

        Incoming data ->
            incoming data m

        Archive action ->
            changeArchive action m


resetTerminal : Terminal -> Terminal
resetTerminal status =
    if status == Missing then
        Missing

    else
        Active


prompt : Model -> Html Msg
prompt m =
    if m.terminal == Missing then
        p [ id "state" ] [ text "Terminal unavailable. The form still runs WebAssembly locally." ]

    else
        let
            line : { text : String, cursor : Int }
            line =
                LineEditor.snapshot m.editor

            result : String
            result =
                case m.state of
                    Invalid _ ->
                        if m.terminal == Overflow then
                            "Too long. Enter to clear."

                        else
                            "Invalid length. Try 301."

                    Broken _ ->
                        "Invalid codec response."

                    _ ->
                        Maybe.map (.bytes >> Length.hex) m.report |> Maybe.withDefault ""

            prefix : String
            prefix =
                "bytes > "

            cell : { row : Int, column : Int }
            cell =
                LineEditor.position { prefix = String.length prefix, columns = m.columns } m.editor

            frame : String
            frame =
                E.encode 0 (E.object [ ( "result", E.string result ), ( "line", E.string line.text ), ( "prefix", E.string prefix ), ( "columns", E.int m.columns ), ( "row", E.int cell.row ), ( "column", E.int cell.column ) ])
        in
        div [ id "console" ]
            [ div [ class "row" ] [ b [ class "label" ] [ text "Ghostty" ], span [] [ text "Local prompt" ] ]
            , p [] [ text "At ", code [] [ text "bytes >" ], text " type a length and press Enter. Use ↑ and ↓ for history." ]
            , Html.node "blar-prompt" [ id "tty", attribute "frame" frame ] []
            ]


view : Model -> Html Msg
view m =
    let
        preset : ( String, String ) -> Html Msg
        preset ( n, title ) =
            button
                [ attribute "data-n" n
                , attribute "aria-pressed"
                    (if Just n == Maybe.map .value m.report then
                        "true"

                     else
                        "false"
                    )
                , onClick (Choose n)
                ]
                [ text title ]

        problem : String
        problem =
            case m.state of
                Invalid reason ->
                    reason

                Broken err ->
                    D.errorToString err

                _ ->
                    ""
    in
    div [ class "workspace" ]
        [ section [ class "bench", id "inspect", attribute "aria-label" "Length inspector" ]
            [ div [ class "controls" ]
                [ div [ class "row" ] [ label [ for "length", class "label" ] [ text "Unsigned decimal · u64" ], button [ id "reset", onClick (Choose initial) ] [ text "Reset ↺" ] ]
                , form [ onSubmit Submit ]
                    [ input [ id "length", value m.draft, onInput Draft, attribute "inputmode" "numeric", attribute "autocomplete" "off", attribute "spellcheck" "false", attribute "aria-describedby" "limit error" ] []
                    , button [ id "encode", type_ "submit" ] [ text "Encode ↵" ]
                    ]
                , p [ id "limit" ] [ text "0 to 18446744073709551615, in bytes" ]
                , p [ id "error", attribute "role" "alert" ] [ text problem ]
                , div [ class "presets", attribute "aria-label" "Sample lengths" ] (List.map preset [ ( "127", "127" ), ( "128", "128" ), ( "301", "301" ), ( initial, "2⁵³ + 1" ), ( "18446744073709551615", "Max u64" ) ])
                , prompt m
                ]
            , Maybe.map (Length.view Pick m.selected) m.report |> Maybe.withDefault (p [] [ text "Waiting for the length codec." ])
            ]
        , Maybe.map Length.compareView m.report |> Maybe.withDefault (text "")
        , Html.map Archive (Peek.view m.peek)
        ]


main : Program () Model Msg
main =
    Browser.element { init = init, view = view, update = update, subscriptions = \_ -> receive Incoming }
