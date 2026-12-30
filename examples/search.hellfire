record Results {
    titles: List<Text>,
    rows: List<Int>
}

fn search(titles: List<Text>, query: Text) -> Results {
    var rows: List<Int> = []
    var i = 0
    while i < len(titles) {
        if text_find(titles[i], query) >= 0 {
            set rows = append(rows, i)
        }
        set i = i + 1
    }
    return Results(titles, rows)
}

fn main(count: Int, query: Text, rename: Bool) -> Int {
    if count < 0 or count > 4096 {
        fail("InvalidCount")
    }
    samples = ["notes", "north", "notebook", "journal", "東京", "café"]
    var titles: List<Text> = []
    var i = 0
    while i < count {
        set titles = append(titles, samples[i % len(samples)])
        set i = i + 1
    }
    var results = Results(titles, [])
    queries = ["n", "no", "not", "no", "", query, "n", "no", "not", query]
    var digest = 0
    set i = 0
    while i < len(queries) {
        if i == 5 and rename and count > 0 {
            set results = Results(put(results.titles, 0, "archive"), [])
        }
        set results = search(results.titles, queries[i])
        set digest = (digest * 31 + len(results.rows)) % 1000000007
        var j = 0
        while j < len(results.rows) {
            set digest = (digest * 31 + results.rows[j]) % 1000000007
            set j = j + 1
        }
        set i = i + 1
    }
    return digest
}
