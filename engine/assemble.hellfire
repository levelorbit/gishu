fn gs_assemble(input: Text, output: Text, format: Text) -> Bool {
    assembly = os_read(input)
    var bytes: List<Int> = []
    if format == "flat" {
        set bytes = arm_encode(assembly)
    } else if format == "object" {
        set bytes = arm_object(assembly)
    } else if format == "hosted" {
        set bytes = arm_native_object(assembly)
    } else {
        fail("InvalidFormat  Choose flat, object or hosted.")
    }
    if not os_save_bytes(output, bytes) {
        fail("FileError  Cannot write ARM64 output to " + output + ".")
    }
    return true
}
