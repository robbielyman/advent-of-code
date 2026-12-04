const std = @import("std");

const Key = bitpack struct {
    x: u32,
    y: u32,
};

pub fn process(gpa: std.mem.Allocator, input: []const u8) !usize {
    var map: std.AutoArrayHashMapUnmanaged(Key, void) = .empty;
    defer map.deinit(gpa);

    var max: u32 = 0;
    var y: u32 = 0;
    var it = std.mem.tokenizeScalar(u8, input, '\n');
    while (it.next()) |line| {
        defer y += 1;
        for (line, 0..) |byte, x| {
            if (byte == '#') try map.put(gpa, .{ .x = @intCast(x), .y = y }, {});
        }
        max = @max(@as(u32, @intCast(line.len)), max);
    }
    max = @max(max, y);

    var count: usize = 0;
    for (map.keys()) |key| {
        const bound = max - @max(key.x, key.y);
        for (1..bound) |usize_n| {
            const n: u32 = @intCast(usize_n);
            const right: Key, const down: Key, const opp: Key = .{
                .{ .x = key.x + n, .y = key.y },
                .{ .x = key.x, .y = key.y + n },
                .{ .x = key.x + n, .y = key.y + n },
            };
            if (map.get(right) != null and map.get(down) != null and map.get(opp) != null) count += 1;
        }
    }
    return count;
}

test process {
    const maps: []const []const u8 = &.{
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
        ,
        \\#...#..
        \\.......
        \\..#...#
        \\.......
        \\#...#..
        \\.......
        \\..#...#
        ,
        \\#.#.#
        \\.....
        \\#.#.#
        \\.....
        \\#.#.#
        ,
        \\#####
        \\#####
        \\#####
        \\#####
        \\#####
        ,
    };
    const squares: []const usize = &.{ 1, 2, 5, 30 };
    const gpa = std.testing.allocator;
    for (maps, squares) |input, expected| {
        const output = try process(gpa, input);
        try std.testing.expectEqual(expected, output);
    }
}
