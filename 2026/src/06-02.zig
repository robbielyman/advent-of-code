const std = @import("std");

const Node = enum(u32) {
    none = 0,
    _,
};

const Coordinate = bitpack struct {
    x: u32,
    y: u32,

    const none: Coordinate = @bitCast(@as(u64, std.math.maxInt(u64)));

    fn toIdx(self: Coordinate, width: u32) usize {
        return self.y * width + self.x;
    }

    fn fromIdx(idx: usize, width: u32) Coordinate {
        return .{
            .x = @intCast(idx % width),
            .y = @divFloor(idx, width),
        };
    }
};

const Val = struct {
    neighbors: [4]Node,
    coordinate: Coordinate,

    const none: Val = .{ .neighbors = @splat(.none), .coordinate = .none };

    fn countNeighbors(self: Val) usize {
        return 4 - std.mem.countScalar(Node, &self.neighbors, .none);
    }

    fn kittyCorner(self: Val, other: Val) bool {
        var count: u8 = 0;
        for (&self.neighbors) |neighbor| {
            if (neighbor == .none) break;
            if (std.mem.indexOfScalar(Node, &other.neighbors, neighbor) != null) count += 1;
        }
        return count == 2;
    }
};

const Map = std.AutoArrayHashMapUnmanaged(Node, Val);

pub const process = processFn(.{
    .{ .x = 47, .y = 30 },
    .{ .x = 29, .y = 59 },
    .{ .x = 56, .y = 35 },
}, @fromBackingInt(2026));

fn processFn(comptime place: [3]Coordinate, comptime find: Node) fn (std.mem.Allocator, []const u8) error{OutOfMemory}!Coordinate {
    return struct {
        fn f(gpa: std.mem.Allocator, input: []const u8) !Coordinate {
            var graph: std.ArrayList(Val) = .empty;
            defer graph.deinit(gpa);
            // parse graph
            {
                var it = std.mem.tokenizeScalar(u8, input, '\n');
                while (it.next()) |line| {
                    const hyphen = std.mem.indexOfScalar(u8, line, '-').?;
                    const node_idx = std.fmt.parseInt(u32, line[0..hyphen], 10) catch unreachable;
                    if (!(node_idx < graph.items.len)) {
                        try graph.appendNTimes(gpa, .none, (node_idx + 1) - graph.items.len);
                    }
                    var iit = std.mem.tokenizeScalar(u8, line[hyphen + 1 ..], ',');
                    while (iit.next()) |token| {
                        const other: Node = @fromBackingInt(std.fmt.parseInt(u32, token, 10) catch unreachable);
                        for (&graph.items[node_idx].neighbors) |*item| {
                            if (item.* == other) break;
                            if (item.* == .none) {
                                item.* = other;
                                break;
                            }
                        } else @panic("overflow!?");
                    }
                    const list = graph.items[node_idx].neighbors;
                    const node: Node = @fromBackingInt(node_idx);
                    for (&list) |connection| {
                        if (connection == .none) break;
                        if (!(@backingInt(connection) < graph.items.len)) {
                            try graph.appendNTimes(gpa, .none, (@backingInt(connection) + 1) - graph.items.len);
                        }
                        for (&graph.items[@backingInt(connection)].neighbors) |*item| {
                            if (item.* == node) break;
                            if (item.* == .none) {
                                item.* = node;
                                break;
                            }
                        } else @panic("overflow");
                    }
                }
            }
            const corner: Node = corner: {
                for (graph.items, 0..) |val, i| {
                    if (val.countNeighbors() == 2) break :corner @fromBackingInt(@intCast(i));
                }
                unreachable;
            };
            const max: u32 = 2 * (std.math.sqrt(graph.items.len) + 2);
            std.log.debug("max: {d}", .{max});
            var map: std.AutoArrayHashMapUnmanaged(Coordinate, Node) = .empty;
            defer map.deinit(gpa);
            try map.put(gpa, .{ .x = 0, .y = 0 }, corner);
            try map.put(gpa, .{ .x = 1, .y = 0 }, graph.items[@backingInt(corner)].neighbors[0]);
            try map.put(gpa, .{ .x = 0, .y = 1 }, graph.items[@backingInt(corner)].neighbors[1]);
            graph.items[@backingInt(corner)].coordinate = .{ .x = 0, .y = 0 };

            var n: u32 = 1;
            while (n <= max) : (n += 1) {
                var coord: Coordinate = .{ .x = n, .y = 0 };
                var keep_going = true;
                while (keep_going) {
                    defer {
                        if (coord.x == 0) keep_going = false else coord = .{ .x = coord.x - 1, .y = coord.y + 1 };
                    }
                    const node = map.get(coord) orelse continue; // we're off the map
                    const entry = graph.items[@backingInt(node)];
                    graph.items[@backingInt(node)].coordinate = coord;
                    if (coord.y == 0) {
                        // we're on the bottom edge of the map
                        const left = map.get(.{ .x = coord.x - 1, .y = coord.y }).?;
                        for (&entry.neighbors) |neighbor| {
                            if (neighbor == .none) break;
                            if (neighbor == left) continue;
                            if (!graph.items[@backingInt(left)].kittyCorner(graph.items[@backingInt(neighbor)])) {
                                // this node goes to the right of us, since does not form a square with left
                                try map.putNoClobber(gpa, .{ .x = coord.x + 1, .y = coord.y }, neighbor);
                                graph.items[@backingInt(neighbor)].coordinate = .{ .x = coord.x + 1, .y = coord.y };
                            } else {
                                // this node goes above us
                                try map.putNoClobber(gpa, .{ .x = coord.x, .y = coord.y + 1 }, neighbor);
                                graph.items[@backingInt(neighbor)].coordinate = .{ .x = coord.x, .y = coord.y + 1 };
                            }
                        }
                    } else {
                        const down = map.get(.{ .x = coord.x, .y = coord.y - 1 }).?; // we're not on the edge so there is something below us
                        for (&entry.neighbors) |neighbor| {
                            if (neighbor == .none) break;
                            if (neighbor == down) continue;
                            if (!graph.items[@backingInt(down)].kittyCorner(graph.items[@backingInt(neighbor)])) {
                                // this node goes above us
                                try map.putNoClobber(gpa, .{ .x = coord.x, .y = coord.y + 1 }, neighbor);
                                graph.items[@backingInt(neighbor)].coordinate = .{ .x = coord.x, .y = coord.y + 1 };
                            } // else this is either left or right of us and in either case we got it already.
                        }
                    }
                }
            }

            const orientations: []const [2]i64 = &.{ .{ 1, 1 }, .{ -1, 1 }, .{ 1, -1 }, .{ -1, -1 } };
            for (orientations) |orn| {
                const sgn_x, const sgn_y = orn;
                const x1: i64 = place[0].x - sgn_x * graph.items[1].coordinate.x;
                const y1: i64 = place[0].y - sgn_y * graph.items[1].coordinate.y;
                const x2: i64 = x1 + sgn_x * graph.items[2].coordinate.x;
                const y2: i64 = y1 + sgn_y * graph.items[2].coordinate.y;
                const x3: i64 = x1 + sgn_x * graph.items[3].coordinate.x;
                const y3: i64 = y1 + sgn_y * graph.items[3].coordinate.y;
                if (x2 == place[1].x and x3 == place[2].x and y2 == place[1].y and y3 == place[2].y) {
                    return .{
                        .x = @intCast(x1 + sgn_x * graph.items[@backingInt(find)].coordinate.x),
                        .y = @intCast(y1 + sgn_y * graph.items[@backingInt(find)].coordinate.y),
                    };
                }
            }
            // now swap x and y
            for (orientations) |orn| {
                const sgn_x, const sgn_y = orn;
                const x1: i64 = place[0].x - sgn_x * graph.items[1].coordinate.y;
                const y1: i64 = place[0].y - sgn_y * graph.items[1].coordinate.x;
                const x2: i64 = x1 + sgn_x * graph.items[2].coordinate.y;
                const y2: i64 = y1 + sgn_y * graph.items[2].coordinate.x;
                const x3: i64 = x1 + sgn_x * graph.items[3].coordinate.y;
                const y3: i64 = y1 + sgn_y * graph.items[3].coordinate.x;
                if (x2 == place[1].x and x3 == place[2].x and y2 == place[1].y and y3 == place[2].y) {
                    return .{
                        .x = @intCast(x1 + sgn_x * graph.items[@backingInt(find)].coordinate.y),
                        .y = @intCast(y1 + sgn_y * graph.items[@backingInt(find)].coordinate.x),
                    };
                }
            }
            unreachable;
        }
    }.f;
}

test process {
    std.testing.log_level = .debug;
    const input =
        \\7-8
        \\6-9,8
        \\1-4,6
        \\5-7,6,2
        \\9-2,4
        \\3-1
        \\8-3
    ;
    const testFn = processFn(.{
        .{ .x = 11, .y = 20 },
        .{ .x = 10, .y = 22 },
        .{ .x = 12, .y = 20 },
    }, @fromBackingInt(7));
    const output = try testFn(std.testing.allocator, input);
    try std.testing.expectEqual(Coordinate{ .x = 12, .y = 22 }, output);
}
