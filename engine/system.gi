host fn os_now() -> Int
host fn os_peak() -> Int
host fn os_arena_start() -> Int
host fn os_arena_stop(token: Int) -> Int
host fn os_arena_release() -> Int
host fn os_cancelled() -> Bool
host fn os_scalar(codepoint: Int) -> Text
host fn os_sha(data: Text) -> Text
host fn os_same(a: Val, b: Val) -> Bool
host fn os_bucket(obj: Val, size: Int) -> Int
host fn os_args() -> List<Text>
host fn os_read(path: Text) -> Text
host fn os_save(path: Text, data: Text, replace: Bool) -> Bool
host fn os_mkdir(path: Text) -> Bool
host fn os_print(stream: Int, data: Text) -> Int
host fn os_line() -> Text
host fn os_packet(count: Int) -> Text
host fn os_child() -> Bool
host fn os_done(status: Int) -> Int
host fn os_context(header: Text) -> Int
host fn os_current() -> Text
host fn os_child_status() -> Int
host fn os_info(platform: Bool) -> Text
host fn os_open_input(path: Text) -> Int
host fn os_next_line(handle: Int) -> Text
host fn os_close_input(handle: Int) -> Int
host fn os_save_bytes(path: Text, data: List<Int>) -> Bool
