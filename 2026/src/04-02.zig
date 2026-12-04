const std = @import("std");

pub fn process(gpa: std.mem.Allocator, input: []const u8) !usize {
    var arr: std.ArrayList(u8) = .empty;
    defer arr.deinit(gpa);
    var it = std.mem.tokenizeScalar(u8, input, '\n');
    while (it.next()) |line| try arr.appendSlice(gpa, line);

    const line = arr.items;
    var instructions: usize = 1;
    instructions: while (instructions < line.len) : (instructions += 1) {
        for (0..instructions) |i| {
            var byte: u8 = '?';
            var pos: usize = i;
            while (pos < line.len) : (pos += instructions) {
                if (byte == '?') byte = line[pos];
                if (byte != line[pos] and line[pos] != '?') continue :instructions; // this length is invalid
            }
        } else break;
    }
    return instructions;
}

test process {
    const input =
        \\rro??
        \\?g
        \\?g???
        \\??r?????
        \\??g?
        \\??
        \\yy?v?o
        \\???v
        \\b?g??
        \\?y??v?or
        \\????r?o
        \\??
        \\?????
        \\?r??v?r
    ;
    try std.testing.expectEqual(16, try process(std.testing.allocator, input));
}
