state pending = false
state delivered = false
state retries = 0

invariant no_retry_after_delivery = not delivered or retries == 0

step send() {
    next pending = true
}

step reply(result: Text) {
    if result == "delivery" {
        next delivered = true
        next pending = false
    }
    if result == "lost_acknowledgement" {
        next delivered = true
    }
    if result == "timeout" {
        next retries = retries + 1
        next pending = false
        emit "retry"
    }
}

simulate receipts {
    depth = 3
    event send when not pending and not delivered and retries == 0
    event reply when pending
}
