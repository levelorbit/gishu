record Event {
    time: Int,
    magnitude: Int,
    selected: Bool
}

record Page {
    cursor: Int,
    lines: List<Int>
}

record Checkout {
    stock: Int,
    reserved: Int,
    failed: Int
}

fn arithmetic(n: Int) -> Int {
    var seed = 17
    var i = 0
    while i < n {
        set seed = (seed * 48271 + i) % 2147483647
        set i = i + 1
    }
    return seed
}

fn labels(n: Int) -> Int {
    var items: List<Text> = []
    var i = 0
    while i < n {
        name = "Straße " + text(i) + " • Café"
        set items = append(items, text_fold(name))
        set i = i + 1
    }
    return len(text_filter(items, "3 •")) + len(text_filter(items, "strasse")) + len(text_filter(items, "no match"))
}

fn ledger(n: Int) -> Int {
    input = text_repeat("79,-643,2,562,", n) + "5"
    cells = split(input, ",")
    var total = 0
    var i = 0
    while i < len(cells) {
        set total = total + (i + 1) * parse_int(cells[i])
        set i = i + 1
    }
    return total
}

fn events(n: Int) -> Int {
    var queue: List<Event> = []
    var i = 0
    while i < n {
        set queue = append(queue, Event(i, (i * 13 + 19) % 1009, i % 3 != 0))
        set i = i + 1
    }
    var total = 0
    set i = 0
    while i < len(queue) {
        e = queue[i]
        if e.selected {
            set total = total + e.time * e.magnitude
        }
        set i = i + 1
    }
    return total
}

fn revisions(n: Int) -> Int {
    var lines: List<Int> = []
    var i = 0
    while i < n {
        set lines = append(lines, i)
        set i = i + 1
    }
    var history: List<Page> = []
    set i = 0
    while i < n {
        pos = (i * 71) % n
        if i % 16 == 0 {
            set history = append(history, Page(pos, lines))
        }
        set lines = put(lines, pos, lines[pos] + i + 1)
        set i = i + 1
    }
    var changes = 0
    set i = len(history)
    while i > 0 {
        set i = i - 1
        earlier = history[i]
        set changes = changes + lines[earlier.cursor] - earlier.lines[earlier.cursor]
        set lines = earlier.lines
    }
    return changes
}

fn transact(account: Checkout, tick: Int) -> Checkout {
    if tick % 13 == 0 {
        return Checkout(account.stock + 7, account.reserved, account.failed)
    }
    if tick % 4 == 0 {
        return Checkout(account.stock, 0, account.failed)
    }
    if account.stock == 0 {
        return Checkout(0, account.reserved, account.failed + 1)
    }
    return Checkout(account.stock - 1, account.reserved + 1, account.failed)
}

fn orders(n: Int) -> Int {
    var account = Checkout(10, 0, 0)
    var i = 0
    while i < n {
        set account = transact(account, i)
        set i = i + 1
    }
    return account.failed * 1000 + account.reserved * 100 + account.stock
}

fn main(n: Int) -> Int {
    return arithmetic(n) + labels(n) + ledger(n) + events(n) + revisions(n) + orders(n)
}
