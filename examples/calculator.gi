fn main(expression: Text) -> Int {
    parts = split(expression, " ")
    if len(parts) != 3 {
        fail("Expected an expression like 6 * 7")
    }
    left = parse_int(parts[0])
    operator = parts[1]
    right = parse_int(parts[2])
    if operator == "+" {
        return left + right
    }
    if operator == "-" {
        return left - right
    }
    if operator == "*" {
        return left * right
    }
    if operator == "/" {
        return left / right
    }
    if operator == "%" {
        return left % right
    }
    fail("Expected +, -, *, / or %")
}
