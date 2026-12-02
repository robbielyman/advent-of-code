const std = @import("std");

pub fn process(_: std.mem.Allocator, input: []const u8) !usize {
    var ret: usize = 0;
    var curr: usize = 0;
    const order = "rvbgyo";
    for (order, 0..) |byte, i| {
        if (byte == '\n') break;
        const tally = std.mem.countScalar(u8, input, byte);
        if (tally > 0) {
            ret += 6 * (tally - 1) + 6 - (i - curr);
            curr = i;
        }
    }
    return ret;
}

test process {
    const inputs: []const []const u8 = &.{
        "rrbbyy",
        "rybryb",
        "vrvbvg",
        "groovyyoyo",
        "roygbvroygbvroygbv",
    };
    const expected: []const usize = &.{ 32, 32, 33, 55, 103 };
    for (inputs, expected) |input, expect| {
        const output = try process(undefined, input);
        try std.testing.expectEqual(expect, output);
    }
}
