const std = @import("std");

const Coordinate = struct {
    x: i32,
    y: i32,

    fn from(coord: Coordinate, diff: Coordinate) Coordinate {
        return .{ .x = coord.x + diff.x, .y = coord.y + diff.y };
    }

    fn between(this: Coordinate, that: Coordinate) Coordinate {
        return .{ .x = @divExact(this.x + that.x, 2), .y = @divExact(this.y + that.y, 2) };
    }
};

const Map = std.StringHashMapUnmanaged(Entry);

const Entry = union(enum) {
    at: Coordinate,
    from: From,
    between: Between,

    const From = struct {
        other: []const u8,
        diff: Coordinate,
    };

    const Between = struct {
        this: []const u8,
        that: []const u8,
    };

    fn is(self: *Entry, map: *const Map) Coordinate {
        switch (self.*) {
            .at => |coord| return coord,
            .from => |from| {
                const other = map.getPtr(from.other).?;
                const coord = other.is(map);
                self.* = .{ .at = coord.from(from.diff) };
                return self.at;
            },
            .between => |between| {
                const this = map.getPtr(between.this).?;
                const that = map.getPtr(between.that).?;
                const a = this.is(map);
                const b = that.is(map);
                self.* = .{ .at = .between(a, b) };
                return self.at;
            },
        }
    }
};

pub fn process(gpa: std.mem.Allocator, input: []const u8) !Coordinate {
    var map: Map = .empty;
    defer map.deinit(gpa);

    var it = std.mem.tokenizeScalar(u8, input, '\n');
    while (it.next()) |line| {
        const is = " is ";
        const len = std.mem.indexOf(u8, line, is).?;
        switch (line[len + is.len]) {
            'a' => {
                const at = "at ";
                const comma = std.mem.indexOfScalar(u8, line, ',').?;
                const coord: Coordinate = .{
                    .x = try std.fmt.parseInt(i32, line[len + is.len + at.len .. comma], 10),
                    .y = try std.fmt.parseInt(i32, line[comma + 1 ..], 10),
                };
                try map.put(gpa, line[0..len], .{ .at = coord });
            },
            'b' => {
                const between = "between ";
                const @"and" = " and ";
                const end = std.mem.indexOf(u8, line, @"and").?;
                try map.put(gpa, line[0..len], .{ .between = .{
                    .this = line[len + is.len + between.len .. end],
                    .that = line[end + @"and".len ..],
                } });
            },
            else => {
                const from = " from ";
                const end = std.mem.indexOf(u8, line, from).?;
                const comma = std.mem.indexOfScalar(u8, line, ',').?;
                const diff: Coordinate = .{
                    .x = try std.fmt.parseInt(i32, line[len + is.len .. comma], 10),
                    .y = try std.fmt.parseInt(i32, line[comma + 1 .. end], 10),
                };
                try map.put(gpa, line[0..len], .{ .from = .{
                    .diff = diff,
                    .other = line[end + from.len ..],
                } });
            },
        }
    }
    map.lockPointers();
    defer map.unlockPointers();
    const shovel = map.getPtr("SHOVEL").?;
    return shovel.is(&map);
}

test process {
    const input =
        \\A is at 10606,13707
        \\B is +17,-161 from A
        \\C is -91,+60 from D
        \\E is at 10379,13888
        \\G is +0,-0 from H
        \\SHOVEL is between F and C
        \\F is at 9960,13817
        \\D is between E and B
    ;
    const output = try process(std.testing.allocator, input);
    const expected: Coordinate = .{ .x = 10185, .y = 13797 };
    try std.testing.expectEqual(expected, output);
}
