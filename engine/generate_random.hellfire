record GenWord {
    hi: Int,
    lo: Int
}

fn gen_word(n: Int) -> GenWord {
    if n < 0 {
        low_bits = n + 9223372036854775807 + 1
        return GenWord(2147483648 + low_bits / 4294967296, low_bits % 4294967296)
    }
    return GenWord(n / 4294967296, n % 4294967296)
}

fn gen_signed(x: GenWord) -> Int {
    if x.hi >= 2147483648 {
        return (x.hi - 4294967296) * 4294967296 + x.lo
    }
    return x.hi * 4294967296 + x.lo
}

fn gen_mod(x: GenWord, n: Int) -> Int {
    return (x.hi % n * (4294967296 % n) + x.lo) % n
}

fn gen_xor32(x: Int, y: Int) -> Int {
    table = "ABCDEFGHIJKLMNOPBADCFEHGJILKNMPOCDABGHEFKLIJOPMNDCBAHGFELKJIPONMEFGHABCDMNOPIJKLFEHGBADCNMPOJILKGHEFCDABOPMNKLIJHGFEDCBAPONMLKJIIJKLMNOPABCDEFGHJILKNMPOBADCFEHGKLIJOPMNCDABGHEFLKJIPONMDCBAHGFEMNOPIJKLEFGHABCDNMPOJILKFEHGBADCOPMNKLIJGHEFCDABPONMLKJIHGFEDCBA"
    var a = x
    var b = y
    var result = 0
    var weight = 1
    while a != 0 and b != 0 {
        nibble = byte_at(table, a % 16 * 16 + b % 16) - 65
        set result = result + weight * nibble
        set weight = weight * 16
        set a = a / 16
        set b = b / 16
    }
    return result + weight * (a + b)
}

fn gen_xor(x: GenWord, y: GenWord) -> GenWord {
    return GenWord(gen_xor32(x.hi, y.hi), gen_xor32(x.lo, y.lo))
}

fn gen_fold(x: GenWord, base: Int) -> GenWord {
    shift = x.hi % base * (4294967296 / base) + x.lo / base
    return GenWord(gen_xor32(x.hi, x.hi / base), gen_xor32(x.lo, shift))
}

fn gen_mul(x: GenWord, a: Int, b: Int, c: Int, d: Int) -> GenWord {
    p = x.lo % 65536
    q = x.lo / 65536
    r = x.hi % 65536
    s = x.hi / 65536
    k = p * a
    l = p * b + q * a + k / 65536
    m = p * c + q * b + r * a + l / 65536
    n = p * d + q * c + r * b + s * a + m / 65536
    return GenWord(n % 65536 * 65536 + m % 65536, l % 65536 * 65536 + k % 65536)
}

fn gen_mix(x: GenWord) -> GenWord {
    lo = x.lo + 2135587861
    a = GenWord((x.hi + 2654435769 + lo / 4294967296) % 4294967296, lo % 4294967296)
    b = gen_mul(gen_fold(a, 1073741824), 58809, 7396, 18285, 48984)
    c = gen_mul(gen_fold(b, 134217728), 4587, 4913, 18875, 38096)
    return gen_fold(c, 2147483648)
}

fn gen_seed(seed: Int, tick: Int, index: Int, name: Text) -> GenWord {
    a = gen_xor(gen_word(seed), gen_mix(gen_word(tick)))
    var result = gen_mix(gen_xor(a, gen_mix(gen_word(index))))
    var i = 0
    while i < byte_count(name) {
        set result = gen_mix(GenWord(result.hi, gen_xor32(result.lo, byte_at(name, i))))
        set i = i + 1
    }
    return result
}

fn gen_pick(seed: GenWord, i: Int, count: Int) -> Int {
    return gen_mod(gen_mix(GenWord(seed.hi, gen_xor32(seed.lo, i))), count)
}
