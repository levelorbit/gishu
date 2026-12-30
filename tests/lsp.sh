bundle=editors/Hellfire.tmbundle
grammar=$bundle/Syntaxes/Hellfire.tmLanguage
plutil -lint -s "$bundle/info.plist" "$grammar" || failed 'Invalid TextMate bundle'
equal Hellfire plutil -extract name raw -o - "$bundle/info.plist"
equal source.hellfire plutil -extract scopeName raw -o - "$grammar"
equal 1 plutil -extract fileTypes raw -o - "$grammar"
equal hellfire plutil -extract fileTypes.0 raw -o - "$grammar"
[ "$(plutil -extract patterns raw -o - "$grammar")" -gt 0 ] || failed 'Empty TextMate grammar'

packet() {
    printf 'Content-Length: %s\r\n\r\n%s' "${#1}" "$1"
}

open_symbols() {
    packet '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"'"$2"'","text":"fn example() -> Int { return 1 }","version":1,"languageId":"hellfire"}}}'
    packet '{"jsonrpc":"2.0","id":'"$1"',"method":"textDocument/documentSymbol","params":{"textDocument":{"uri":"'"$2"'"}}}'
}

{
    packet '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
    packet '{"jsonrpc":"2.0","method":"initialized","params":{}}'
    packet '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///sample.hellfire","text":"fn main()->Int{var x=0 set x=x+1 return x} optimize tune{minimize memory preserve behavior}","version":1,"languageId":"hellfire"}}}'
    packet '{"jsonrpc":"2.0","id":2,"method":"textDocument/documentSymbol","params":{"textDocument":{"uri":"file:///sample.hellfire"}}}'
    packet '{"jsonrpc":"2.0","id":3,"method":"textDocument/definition","params":{"textDocument":{"uri":"file:///sample.hellfire"},"position":{"line":0,"character":40}}}'
    open_symbols 4 file:///old.gi
    open_symbols 5 vscode-remote://w/project/old.gi
    open_symbols 6 'file:///old.gi#sample.hellfire'
    open_symbols 7 untitled:/project/old.gi
    open_symbols 8 'file:///sample.hellfire?revision=test'
    open_symbols 9 'vscode-remote://w/project/sample.hellfire#L1'
    open_symbols 10 untitled:hellfire
    open_symbols 11 untitled:/project.v2/Untitled-1
    packet '{"jsonrpc":"2.0","id":12,"method":"shutdown","params":null}'
    packet '{"jsonrpc":"2.0","method":"exit"}'
} | ./hellfire lsp >"$sandbox/replies"
release=$(./hellfire --version | awk '{ print $2 }')
for field in "\"version\":\"$release\"" '"positionEncoding":"utf-16"' '"diagnostics":[]' '"name":"tune","detail":"plan"' \
    '"uri":"file:///sample.hellfire"' '"character":19' '"id":12,"result":null'; do
    grep -Fq "$field" "$sandbox/replies" || failed "Missing LSP field $field"
    passed
done
for id in 4 5 6 7; do
    grep -Fq "\"id\":$id,\"error\":{\"code\":-32602,\"message\":\"Document is not open\"" "$sandbox/replies" ||
        failed "Editor accepted an unsupported extension in request $id"
    passed
done
for id in 8 9 10 11; do
    grep -Fq "\"id\":$id,\"result\":[{\"name\":\"example\"" "$sandbox/replies" ||
        failed "Editor rejected a Hellfire document in request $id"
    passed
done
printf 'PASS     Editor connection, diagnostics, symbol outline, definition and shutdown\n'
