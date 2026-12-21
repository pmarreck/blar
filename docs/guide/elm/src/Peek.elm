module Peek exposing (Action(..), Model, ResultState, init, request, update, view)

import Html exposing (Html, button, code, div, form, h2, input, label, option, p, pre, section, select, span, text, textarea)
import Html.Attributes exposing (attribute, class, for, id, maxlength, selected, type_, value)
import Html.Events exposing (onClick, onInput, onSubmit)
import Json.Decode as D
import Json.Encode as E


type Action
    = Path String
    | Note String
    | Flag String
    | Run
    | Sample String String
    | Reset
    | Reply D.Value


type ResultState
    = Draft
    | Running Int
    | Completed Int String String
    | Failed String


type alias Model =
    { path : String, note : String, flag : String, status : ResultState, serial : Int }


init : Model
init =
    { path = "[1][0]", note = "porch light on\n", flag = "--type", status = Draft, serial = 0 }


request : Model -> ( Model, Maybe E.Value )
request m =
    if not (List.member m.flag flags) || String.length m.path > 256 || String.length m.note > 4096 then
        ( { m | status = Failed "Check the option, path and file size." }, Nothing )

    else
        let
            next : Int
            next =
                m.serial + 1
        in
        ( { m | serial = next, status = Running next }
        , Just
            (E.object
                [ ( "kind", E.string "peek" ), ( "id", E.int next ), ( "path", E.string m.path ), ( "note", E.string m.note ), ( "flag", E.string m.flag ) ]
            )
        )


update : Action -> Model -> ( Model, Maybe E.Value )
update action m =
    case action of
        Note s ->
            ( { m | note = s, status = Draft }, Nothing )

        Flag flag ->
            ( { m | flag = flag, status = Draft }, Nothing )

        Path path ->
            ( { m | path = path, status = Draft }, Nothing )

        Reset ->
            request { init | serial = m.serial }

        Sample path flag ->
            request { m | path = path, flag = flag }

        Run ->
            request m

        Reply payload ->
            case m.status of
                Running expected ->
                    case D.decodeValue (D.map4 (\i rc s err -> ( i, Completed rc s err )) (D.field "id" D.int) (D.field "exit" D.int) (D.field "output" D.string) (D.field "diagnostic" D.string)) payload of
                        Ok ( i, status ) ->
                            if expected /= i then
                                ( m, Nothing )

                            else
                                ( { m | status = status }, Nothing )

                        Err e ->
                            ( { m | status = Failed (D.errorToString e) }, Nothing )

                _ ->
                    ( m, Nothing )


flags : List String
flags =
    [ "--type", "", "--hex", "--json" ]


view : Model -> Html Action
view m =
    section [ id "peek" ]
        [ h2 [] [ text "Look inside a sample archive" ]
        , p [] [ text "Edit note.txt. Each run builds a fresh, uncompressed miniBLAR archive in memory and runs the CLI’s peek parser on it. Only this sample is available here. Use the native CLI for local files, compression and extraction." ]
        , label [ for "note" ] [ text "note.txt · up to 4,096 UTF-8 bytes" ]
        , textarea [ id "note", maxlength 4096, value m.note, onInput Note ] []
        , p [] [ text "Try [1] for the file list or [1][0][1] for its first file’s contents. The default display uses printable-binary, where ␣ marks a space. Choose --hex to see the original bytes." ]
        , form [ onSubmit Run ]
            [ code [] [ text "blar peek trip.mblar" ]
            , input [ id "path", attribute "aria-label" "Path inside the sample", maxlength 256, value m.path, onInput Path ]
                []
            , select [ id "flag", attribute "aria-label" "Display option", onInput Flag ]
                (List.map
                    (\f ->
                        option [ selected (m.flag == f), value f ]
                            [ text
                                (if f == "" then
                                    "Default"

                                 else
                                    f
                                )
                            ]
                    )
                    flags
                )
            , button [ id "run", type_ "submit" ] [ text "Run ↵" ]
            ]
        , div [ class "presets" ]
            [ button [ onClick (Sample "[1][0][0][pa]" "") ] [ text "File name" ]
            , button [ onClick (Sample "[1][0][1]" "") ] [ text "Contents" ]
            , button [ onClick (Sample "[1].count" "") ] [ text "File count" ]
            , button [ id "restore", onClick Reset ] [ text "Reset sample" ]
            ]
        , div [ id "response", attribute "aria-live" "polite" ]
            (case m.status of
                Draft ->
                    [ text "Run to inspect this sample." ]

                Running _ ->
                    [ text "Reading…" ]

                Failed problem ->
                    [ text problem ]

                Completed rc s err ->
                    [ span [ id "exit" ] [ text ("Exit " ++ String.fromInt rc) ], pre [ id "stdout" ] [ text s ], pre [ id "stderr" ] [ text err ] ]
            )
        ]
