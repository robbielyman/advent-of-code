const std = @import("std");

const Node = enum(u32) {
    none = std.math.maxInt(u32),
    _,
};

const Val = struct {
    neighbors: [4]Node = @splat(.none),
    distance: u32 = std.math.maxInt(u32),

    fn countNeighbors(self: Val) usize {
        return 4 - std.mem.countScalar(Node, &self.neighbors, .none);
    }
};

const Map = std.AutoArrayHashMapUnmanaged(Node, Val);

pub fn process(gpa: std.mem.Allocator, input: []const u8) !u32 {
    var map: Map = .empty;
    defer map.deinit(gpa);
    var it = std.mem.tokenizeScalar(u8, input, '\n');
    while (it.next()) |line| {
        const hyphen = std.mem.indexOfScalar(u8, line, '-').?;
        const node: Node = @fromBackingInt(std.fmt.parseInt(u32, line[0..hyphen], 10) catch unreachable);
        const ret = try map.getOrPut(gpa, node);
        if (!ret.found_existing) ret.value_ptr.* = .{};
        var iit = std.mem.tokenizeScalar(u8, line[hyphen + 1 ..], ',');
        while (iit.next()) |token| {
            const other: Node = @fromBackingInt(std.fmt.parseInt(u32, token, 10) catch unreachable);
            for (&ret.value_ptr.neighbors) |*item| {
                if (item.* == other) break;
                if (item.* == .none) {
                    item.* = other;
                    break;
                }
            } else @panic("overflow!?");
        }
        const list = ret.value_ptr.neighbors;
        for (&list) |connection| {
            if (connection == .none) break;
            const rret = try map.getOrPut(gpa, connection);
            if (!rret.found_existing) {
                rret.value_ptr.* = .{};
                rret.value_ptr.neighbors[0] = node;
            } else {
                for (&rret.value_ptr.neighbors) |*item| {
                    if (item.* == node) break;
                    if (item.* == .none) {
                        item.* = node;
                        break;
                    }
                } else @panic("overflow");
            }
        }
    }
    var corners: [4]Node = @splat(.none);
    var i: usize = 0;
    for (map.keys(), map.values()) |key, *val| {
        if (val.countNeighbors() < 2) @panic("too small!");
        if (val.countNeighbors() == 2) {
            val.distance = 0;
            corners[i] = key;
            i += 1;
        }
    }
    std.debug.assert(i == 4);
    loop: while (true) {
        for (map.values()) |*val| {
            var distances: [4]u32 = @splat(std.math.maxInt(u32));
            for (&val.neighbors, &distances) |neighbor, *dist| {
                if (neighbor == .none) break;
                dist.* = map.get(neighbor).?.distance +| 1;
            }
            const new = std.mem.min(u32, &distances);
            if (new < val.distance) {
                val.distance = new;
                continue :loop;
            }
        } else break;
    }
    const Context = struct {
        vals: []const Val,

        pub fn lessThan(c: @This(), a: usize, b: usize) bool {
            return c.vals[a].distance > c.vals[b].distance;
        }
    };
    const c: Context = .{ .vals = map.values() };
    map.sort(c);
    return @backingInt(map.keys()[0]);
}

test process {
    const input =
        \\7-8
        \\6-9,8
        \\1-4,6
        \\5-7,6,2
        \\9-2,4
        \\3-1
        \\8-3
    ;
    const output = try process(std.testing.allocator, input);
    try std.testing.expectEqual(6, output);
}
