const std = @import("std");

const Key = bitpack struct {
    x: u32,
    y: u32,
};

pub fn process(gpa: std.mem.Allocator, input: []const u8) !usize {
    var map: std.AutoHashMapUnmanaged(Key, void) = .empty;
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
    for (0..max) |j| for (0..max) |i| {
        const key: Key = .{ .x = @intCast(j), .y = @intCast(i) };
        const bound = max - @max(key.x, key.y);
        for (1..bound) |usize_n| for (0..usize_n) |usize_r| {
            const r: u32 = @intCast(usize_r);
            const n: u32 = @intCast(usize_n);
            const left: Key, const right: Key, const down: Key, const opp: Key = .{
                .{ .x = key.x + r, .y = key.y },
                .{ .x = key.x + n, .y = key.y + r },
                .{ .x = key.x, .y = key.y + (n - r) },
                .{ .x = key.x + (n - r), .y = key.y + n },
            };
            if (map.get(left) != null and map.get(right) != null and map.get(down) != null and map.get(opp) != null) count += 1;
        };
    };
    return count;
}

test process {
    const maps: []const []const u8 = &.{
        \\....#..
        \\.......
        \\#......
        \\.......
        \\......#
        \\.......
        \\..#....
        ,
        \\..#....
        \\....#..
        \\.#....#
        \\...#...
        \\#....#.
        \\..#....
        \\....#..
        ,
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
        ,
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        ,
    };
    const squares: []const usize = &.{ 1, 6, 5, 196 };
    const gpa = std.testing.allocator;
    for (maps, squares) |input, expected| {
        const output = try process(gpa, input);
        try std.testing.expectEqual(expected, output);
    }
}
