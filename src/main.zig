const std = @import("std");
const reader = @import("reader.zig");
const utils = @import("utils.zig");

pub fn main() !void {
    const allocator = std.heap.page_allocator;

    var args_it = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args_it);

    if (args_it.len < 2) {
        utils.printHelp();
        return;
    }

    var stop_at_first = false;

    var positional_count: usize = 0;
    var file_args: [2][]const u8 = undefined;

    for (args_it[1..]) |arg| {
        if (std.mem.eql(u8, arg, "-h") or std.mem.eql(u8, arg, "--help")) {
            utils.printHelp();
            return;
        } else if (std.mem.eql(u8, arg, "--stop-at-first")) {
            stop_at_first = true;
        } else {
            if (positional_count >= 2) {
                std.debug.print("Error: Too many file arguments.\n", .{});
                utils.printHelp();
                return;
            }
            file_args[positional_count] = arg;
            positional_count += 1;
        }
    }

    if (positional_count != 2) {
        std.debug.print("Error: Expected 2 file arguments.\n", .{});
        utils.printHelp();
        return;
    }

    const file1 = file_args[0];
    const file2 = file_args[1];

    const data1 = reader.readFileAlloc(allocator, file1) catch |err| {
        std.debug.print("Error reading '{s}': {any}\n", .{ file1, err });
        return err;
    };
    defer allocator.free(data1);

    const data2 = reader.readFileAlloc(allocator, file2) catch |err| {
        std.debug.print("Error reading '{s}': {any}\n", .{ file2, err });
        return err;
    };
    defer allocator.free(data2);

    const filetype1 = detectFileType(data1);
    const filetype2 = detectFileType(data2);
    const filetype = if (filetype1 == filetype2) filetype1 else .unknown;

    switch (filetype) {
        .text => diffTextFiles(data1, data2, stop_at_first),
        .binary, .executable => diffBinaryFiles(data1, data2, stop_at_first),
        else => diffUnknownFiles(data1, data2, stop_at_first),
    }
    std.process.exit(0);
}

const FileType = enum { text, binary, executable, unknown };

fn detectFileType(data: []const u8) FileType {
    var printable: usize = 0;
    var nonprintable: usize = 0;
    for (data) |b| {
        if ((b >= 0x20 and b <= 0x7E) or b == '\n' or b == '\r' or b == '\t') {
            printable += 1;
        } else {
            nonprintable += 1;
        }
    }
    if (data.len > 0 and (printable * 100 / data.len) > 90) {
        return .text;
    }

    if (data.len >= 4 and ((data[0] == 0x7F and data[1] == 'E' and data[2] == 'L' and data[3] == 'F') or
        (data[0] == 0xCF and data[1] == 0xFA) or (data[0] == 0xFE and data[1] == 0xED)))
    {
        return .executable;
    }

    return .binary;
}

fn diffTextFiles(data1: []const u8, data2: []const u8, stop_at_first: bool) void {
    var lines1 = std.mem.tokenizeScalar(u8, data1, '\n');
    var lines2 = std.mem.tokenizeScalar(u8, data2, '\n');
    var i: usize = 0;
    var diff_found = false;
    while (lines1.next()) |line1| {
        const line2 = lines2.next() orelse null;
        if (line2 == null or !std.mem.eql(u8, line1, line2.?)) {
            diff_found = true;
            std.debug.print("- {s}\n", .{line1});
            if (line2) |l2| std.debug.print("+ {s}\n", .{l2});
            if (stop_at_first) return;
        }
        i += 1;
    }
    while (lines2.next()) |line2| {
        diff_found = true;
        std.debug.print("+ {s}\n", .{line2});
        if (stop_at_first) return;
    }
    if (!diff_found) std.debug.print("Files are identical!\n", .{});
}

fn diffBinaryFiles(data1: []const u8, data2: []const u8, stop_at_first: bool) void {
    const len = if (data1.len < data2.len) data1.len else data2.len;
    var diff_found = false;
    const context: usize = 4;
    var last_diff: usize = std.math.maxInt(usize);
    var i: usize = 0;
    while (i < len) : (i += 1) {
        const b1 = data1[i];
        const b2 = data2[i];
        if (b1 != b2) {
            diff_found = true;
            const start = if (i > context) i - context else 0;
            const end = if (i + context + 1 < len) i + context + 1 else len;
            if (last_diff == std.math.maxInt(usize) or (last_diff + context) < i) {
                std.debug.print("\n@@ offset 0x{x:0>6} @@\n", .{i});
                std.debug.print("  file1: ", .{});
                for (start..end) |j| {
                    if (j == i) {
                        std.debug.print("[{x:0>2}]", .{data1[j]});
                    } else {
                        std.debug.print(" {x:0>2}", .{data1[j]});
                    }
                }
                std.debug.print("\n  file2: ", .{});
                for (start..end) |j| {
                    if (j == i) {
                        std.debug.print("[{x:0>2}]", .{data2[j]});
                    } else {
                        std.debug.print(" {x:0>2}", .{data2[j]});
                    }
                }
                std.debug.print("\n", .{});
            }
            last_diff = i;
            if (stop_at_first) return;
        }
    }
    if (data1.len != data2.len) {
        std.debug.print("\nFiles have different lengths: {d} vs {d}\n", .{ data1.len, data2.len });
        diff_found = true;
    }
    if (!diff_found) std.debug.print("Files are identical!\n", .{});
}

fn diffUnknownFiles(data1: []const u8, data2: []const u8, stop_at_first: bool) void {
    const len = if (data1.len < data2.len) data1.len else data2.len;
    var diff_found = false;
    const context: usize = 4;
    var last_diff: usize = std.math.maxInt(usize);
    var i: usize = 0;
    while (i < len) : (i += 1) {
        const b1 = data1[i];
        const b2 = data2[i];
        if (b1 != b2) {
            diff_found = true;
            const start = if (i > context) i - context else 0;
            const end = if (i + context + 1 < len) i + context + 1 else len;
            if (last_diff == std.math.maxInt(usize) or (last_diff + context) < i) {
                std.debug.print("\n@@ index {d} @@\n", .{i});
                std.debug.print("  file1: ", .{});
                for (start..end) |j| {
                    if (j == i) {
                        std.debug.print("[{x:0>2}]", .{data1[j]});
                    } else {
                        std.debug.print(" {x:0>2}", .{data1[j]});
                    }
                }
                std.debug.print("\n  file2: ", .{});
                for (start..end) |j| {
                    if (j == i) {
                        std.debug.print("[{x:0>2}]", .{data2[j]});
                    } else {
                        std.debug.print(" {x:0>2}", .{data2[j]});
                    }
                }
                std.debug.print("\n", .{});
            }
            last_diff = i;
            if (stop_at_first) return;
        }
    }
    if (data1.len != data2.len) {
        std.debug.print("\nFiles have different lengths: {d} vs {d}\n", .{ data1.len, data2.len });
        diff_found = true;
    }
    if (!diff_found) std.debug.print("Files are identical!\n", .{});
}
