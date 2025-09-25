const std = @import("std");

pub fn printHelp() void {
    std.debug.print(
        \\Usage: zbiff <file1> <file2>
        \\Compare two binary (or really any type of) file byte-by-byte and show their differences,
        \\or if they are equal.
        \\
        \\Options:
        \\  --stop-at-first    Rather than searching for all differences in the files, stop once the first one is found
        \\  -h, --help   Show this help message
        \\
    , .{});
}
