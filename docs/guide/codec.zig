// The unsigned length written by BLIP's writeLPHeader, without the container.
const blip = @import("blip");
comptime {
    _ = @import("peek.zig");
}
var bytes: [10]u8 = undefined;

// A single instance owns this scratch space until the next call.
export fn buffer() [*]u8 {
    return &bytes;
}

export fn encode(value: u64) usize {
    return blip.encode(value, &bytes) catch unreachable;
}

export fn uleb(value: u64) usize {
    return blip.encoding.leb128.encode(value, &bytes) catch unreachable;
}

// @big_o {"function":"codec.decode","id":"length","n":"bytes (1..9)","work":"payload reads","model":"O(n)"}
export fn decode(len: usize) u64 {
    if (len == 0 or len > 9 or bytes[0] > 0x88) @trap();
    const decoded = blip.decode(bytes[0..len]) catch @trap();
    if (decoded.bytes_read != len) @trap();
    return decoded.value;
}
