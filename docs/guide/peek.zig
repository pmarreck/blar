// One in-memory file, with no access to a host filesystem. The native
// blar CLI uses the same BLIP path parser and display implementation.
const std = @import("std");
const blip = @import("blip");
const archive = @import("archive");

var input: [256 + 4096]u8 = undefined;
var workspace: [512 * 1024]u8 = undefined;
var result: []const u8 = "";
var diagnostic: []const u8 = "";
var sample: []const u8 = "";

export fn arguments() [*]u8 {
    return &input;
}

export fn output() [*]const u8 {
    return result.ptr;
}

export fn outputLength() usize {
    return result.len;
}

export fn errors() [*]const u8 {
    return diagnostic.ptr;
}

export fn errorsLength() usize {
    return diagnostic.len;
}

export fn archiveBytes() [*]const u8 {
    return sample.ptr;
}

export fn archiveLength() usize {
    return sample.len;
}

export fn peek(path_len: usize, note_len: usize, json: bool, hex: bool) u32 {
    result = "";
    diagnostic = "";
    sample = "";
    if (path_len > 256 or note_len > 4096) return 1;
    var arena = std.heap.FixedBufferAllocator.init(&workspace);
    const alloc = arena.allocator();
    sample = archive.createArchive(alloc, &.{.{
        .path = "note.txt",
        .content = input[256..][0..note_len],
    }}) catch {
        diagnostic = "Could not build the sample archive.";
        return 2;
    };

    const display = blip.peek_mod.peekDisplay(alloc, sample, input[0..path_len], .{
        .json = json,
        .hex = hex,
    }) catch {
        diagnostic = "This accessor cannot read that container.";
        return 2;
    };
    result = display.stdout_buf;
    diagnostic = display.stderr_buf;
    return if (display.is_error) 2 else 0;
}
