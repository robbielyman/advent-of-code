const std = @import("std");

pub fn process(_: std.mem.Allocator, input: []const u8) !u64 {
    var ret: i64 = 0;
    var curr: i8 = 0;
    for (input) |byte| {
        const next: i8 = switch (byte) {
            'r' => 0,
            'o' => 1,
            'y' => 2,
            'g' => 3,
            'b' => 4,
            'v' => 5,
            '\n' => break,
            else => return error.BadInput,
        };
        const dist = @mod(next - curr - 1, 6) + 1;
        ret += dist;
        curr = next;
    }
    return @intCast(ret);
}

test process {
    const inputs: []const []const u8 = &.{
        "roygbv",
        "vbgyor",
        "vvvvvv",
    };
    const expected: []const u64 = &.{ 11, 30, 35 };
    for (inputs, expected) |input, expect| {
        const output = try process(undefined, input);
        try std.testing.expectEqual(expect, output);
    }
}
