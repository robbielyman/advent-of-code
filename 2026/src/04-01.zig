const std = @import("std");

pub fn process(_: std.mem.Allocator, input: []const u8) !usize {
    var it = std.mem.tokenizeScalar(u8, input, '\n');
    var ret: usize = 0;
    while (it.next()) |line| {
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
        ret += instructions;
    }
    return ret;
}

test process {
    const input =
        \\rgbrgbrgbr
        \\?rv
        \\o??v???y
        \\??bg?v??
        \\??b?????
        \\???
    ;
    try std.testing.expectEqual(16, try process(undefined, input));
}
