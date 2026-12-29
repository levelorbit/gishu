packet() {
    printf 'Content-Length: %s\r\n\r\n%s' "${#1}" "$1"
}

{
    packet '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
    packet '{"jsonrpc":"2.0","method":"initialized","params":{}}'
    packet '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///sample.gi","text":"fn main()->Int{var x=0 set x=x+1 return x} optimize tune{minimize memory preserve behavior}","version":1,"languageId":"hellfire"}}}'
    packet '{"jsonrpc":"2.0","id":2,"method":"textDocument/documentSymbol","params":{"textDocument":{"uri":"file:///sample.gi"}}}'
    packet '{"jsonrpc":"2.0","id":3,"method":"textDocument/definition","params":{"textDocument":{"uri":"file:///sample.gi"},"position":{"line":0,"character":40}}}'
    packet '{"jsonrpc":"2.0","id":4,"method":"shutdown","params":null}'
    packet '{"jsonrpc":"2.0","method":"exit"}'
} | ./hellfire lsp >"$sandbox/replies"
release=$(./hellfire --version | awk '{ print $2 }')
for field in "\"version\":\"$release\"" '"positionEncoding":"utf-16"' '"diagnostics":[]' '"name":"tune","detail":"plan"' '"character":19' '"id":4,"result":null'; do
    grep -Fq "$field" "$sandbox/replies" || failed "Missing LSP field $field"
    passed
done
printf 'PASS     Editor connection, diagnostics, symbol outline, definition and shutdown\n'
