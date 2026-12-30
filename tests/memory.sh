program 'a!a' 'fn main() -> Text { var x = "a" saved = x set x = x + "!" return x + saved }'
program 'ab' 'record Item { s: Text }
fn select(items: List<Item>) -> Text { first = items[0] return first.s }
fn main() -> Text { return select([Item("a" + "b")]) }'
program 'bc' 'record Book { pages: List<Text> }
fn main() -> Text { var b = Book(["a", "bc"]) pages = b.pages set b = Book(["d"]) return pages[1] }'
program 'entry' 'fn pick_text(v: Text, select_first: Bool) -> Text {
    item = v + "ry"
    if select_first { return item }
    return v
}
fn main() -> Text { return pick_text("en" + "t", true) }'
program 'ABC' 'fn many(a:Text,b:Int,c:Int,d:Int,e:Int,f:Int,g:Int,h:Int,i:Text,j:Int,k:Text)->Text{return a+i+k}
fn main()->Text{ return many("A"+"",2,3,4,5,6,7,8,"B"+"",10,"C"+"") }'
program 45 'fn main()->Int { var i = 0 var total = 0 while i < 10 {
    values = [i, i + 1] set total = total + values[0] set i = values[1]
} return total }'
program 17 'fn other(xs: List<Int>) -> Int { return xs[0] }
fn main() -> Int { xs = [17, 18] return other(xs) }'
program 'abc' 'fn make(s: Text) -> List<Text> { xs = [s, s + "c"] return xs }
fn main() -> Text { return make("a" + "b")[1] }'
program 'first' 'fn main() -> Text { var t = "first" xs = [t, "other"] set t = "second" return xs[0] }'
program 'hello' 'fn main() -> Text { base = "hel" + "lo" words = [base, "there"] return words[0] }'
invalid UnknownField 'record Pair { x: Int } fn main()->Int { p = Pair(1) return p.y }'
invalid TypeMismatch 'fn main()->Int { a = [1] return a[false] }'
invalid ImmutableBinding 'fn main()->Int { a = [1] set a = [2] return a[0] }'
printf '%s\n' 'fn main()->Int { return len([2, 1 / 0]) }' >"$sandbox/fault.hellfire"
reject DivideByZero ./hellfire run "$sandbox/fault.hellfire"
printf '%s\n' 'record P { a: Int, b: Int } fn main() -> Int { return P(1, 1 / 0).a }' >"$sandbox/fault.hellfire"
reject DivideByZero ./hellfire run "$sandbox/fault.hellfire"
printf '%s\n' 'fn main()->Int { return [1 / 0, 0][9223372036854775807 + 1] }' >"$sandbox/fault.hellfire"
reject DivideByZero ./hellfire run "$sandbox/fault.hellfire"
cat >"$sandbox/loan.hellfire" <<'GI'
record Document { pages: List<Text> }
fn title_matches(doc: Document, title: Text) -> Bool {
    pages = doc.pages
    heading = pages[0]
    return len(pages) > 0 and byte_count(heading) > 0 and heading == title
}
fn same(a: Document, b: Text) -> Bool {
    return title_matches(a, b)
}
GI
./hellfire emit "$sandbox/loan.hellfire" >"$sandbox/loan.s"
if grep -Eq '_gi_(retain|drop|empty|append)' "$sandbox/loan.s"; then failed "Read-only access used an ownership operation"; fi
passed
cat >"$sandbox/fixed.hellfire" <<'GI'
record Point { x: Int, y: Int }
fn score(k: Int) -> Int {
    p = Point(1, 38 + k)
    row = [p.x, p.y, 3]
    return row[k] + len(row) + [2,3,4][k] + Point(1,2).x
}
fn elsewhere() -> Text { return "outside" }
GI
equal 46 ./hellfire call "$sandbox/fixed.hellfire" score 1
reject Bounds ./hellfire call "$sandbox/fixed.hellfire" score -1
reject Bounds ./hellfire call "$sandbox/fixed.hellfire" score 3
reject BareUnsupported ./hellfire emit "$sandbox/fixed.hellfire" elsewhere --profile bare
./hellfire emit "$sandbox/fixed.hellfire" score --profile bare >"$sandbox/stack.s"
if grep -Eq 'bl _gi_|_g_elsewhere|\.section' "$sandbox/stack.s"; then failed "Non-escaping values required a runtime"; fi
passed
./hellfire build "$sandbox/fixed.hellfire" --entry score --profile bare -o "$sandbox/fixed.o"
equal '' nm -u "$sandbox/fixed.o"
./hellfire build "$sandbox/fixed.hellfire" --entry score --profile bare --format flat -o "$sandbox/fixed.bin"
./hellfire build examples/add.hellfire --entry add --profile bare --format flat -o "$sandbox/add.bin"
equal '000001ab4700005402000014c0035fd6200020d4' /usr/bin/xxd -p "$sandbox/add.bin"
cat >"$sandbox/flat.s" <<'ASM'
.text
.globl _main
_main:
    stp x29, x30, [sp, #-16]!
    mov x0, #1
    bl L_score
    mov x1, #4
    bl L_add
    ldp x29, x30, [sp], #16
    sub x0, x0, #50
    ret
L_score:
.incbin "fixed.bin"
L_add:
.incbin "add.bin"
ASM
(
    cd "$sandbox"
    xcrun as -arch arm64 flat.s -o flat.o
    xcrun ld -arch arm64 -syslibroot "$sdk" -platform_version macos 14.0 14.0 -dead_strip -lSystem -o flat flat.o
    ./flat
) || failed 'Raw ARM64 execution'
passed
if nm "$calc" | grep -Eq '_g_(gs_|ev_|os_|ex_)|_ga_|_gi_arena'; then failed "Calculator included simulation or arena symbols"; fi
passed
printf 'PASS     Inferred borrows, local lifetimes, snapshots and freestanding ARM64 execution\n'
packed_source="$sandbox/packed lists.hellfire"
cat >"$packed_source" <<'GI'
fn make(n: Int) -> List<Int> {
    return [n,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,n+31]
}
fn main(n: Int) -> Int {
    values = make(n)
    return values[0] + values[15] + values[31]
}
optimize allocation {
    minimize requested_bytes
    preserve behavior
}
GI
equal 56 ./hellfire run "$packed_source" 5
expect_status 0 MEASURED ./hellfire optimize "$packed_source" --inputs 5 --json
equal 1 /usr/bin/plutil -extract candidates.0.allocations raw -o - "$sandbox/report.json"
equal 288 /usr/bin/plutil -extract candidates.0.requested_bytes raw -o - "$sandbox/report.json"
./hellfire emit "$packed_source" main >"$sandbox/packed.s"
grep -q '^bl _gi_pack_scalars8$' "$sandbox/packed.s" || failed "Missed a scalar list literal with 32 values"
if grep -q 'bl _gi_append' "$sandbox/packed.s"; then failed "Built a short list one item at a time"; fi
passed
sed 's/30,n+31]/30,n+31,n+32]/' "$packed_source" >"$sandbox/longer.hellfire"
equal 56 ./hellfire run "$sandbox/longer.hellfire" 5
program true 'fn flags(n:Int)->List<Bool>{return [false,n>1,true,n<=1,true]}
fn main()->Bool {
    var values=flags(2)
    snapshot=values
    set values=append(values,false)
    set values=put(values,1,false)
    return snapshot[1] and not values[1] and len(values)==6 and len(snapshot)==5 and not snapshot[3]
}'
program 73 'fn pair(n:Int)->List<Int>{return [n,-n,n+1]}
fn main()->Int {
    var values=pair(28)
    var i=3
    while i<16390 {
        set values=append(values,i)
        set i=i+1
    }
    before=values
    set values=put(values,1,45)
    return values[1]+before[0]+values[16389]-before[16389]
}'
printf '%s\n' 'fn values(n:Int)->List<Int>{return [1/n,9223372036854775807+1]} fn main()->Int{return values(0)[0]}' >"$sandbox/left.hellfire"
reject DivideByZero ./hellfire run "$sandbox/left.hellfire"
printf '%s\n' 'fn values(n:Int)->List<Int>{return [9223372036854775807+1,1/n]} fn main()->Int{return values(0)[0]}' >"$sandbox/right.hellfire"
reject Overflow ./hellfire run "$sandbox/right.hellfire"
printf 'PASS     Packed scalar literals, list growth, value snapshots and evaluation order\n'
