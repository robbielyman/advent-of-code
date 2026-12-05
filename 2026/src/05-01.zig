const std = @import("std");

const V = bitpack struct {
    alive: bool,
    step: u7,
};

const Map = std.AutoArrayHashMapUnmanaged(usize, V);

fn append(map: *Map, gpa: std.mem.Allocator, number: usize, step: u7, input: []const u8) !void {
    var it = std.mem.tokenizeScalar(u8, input, ' ');
    while (it.next()) |token| {
        if (token.len < 3) continue; // probably a newline
        const new = new: {
            if (std.mem.eql(u8, token, "[bksp]")) {
                // deleting a digit is the same as floor division by 10
                break :new @divFloor(number, 10);
            } else if (std.mem.eql(u8, token, "[oct]")) {
                var buf: [128]u8 = undefined;
                const string = std.mem.print(&buf, "{o}", .{number}) catch unreachable;
                break :new std.fmt.parseInt(usize, string, 10) catch unreachable;
            } else if (std.mem.indexOf(u8, token, "->")) |index| {
                std.debug.assert(index == 2 and token.len == 6); // token is [X->Y], where X and Y are single characters
                var buf: [128]u8 = undefined;
                const string = try std.mem.print(&buf, "{d}", .{number});
                for (string) |*byte| {
                    if (byte.* == token[1]) byte.* = token[4];
                }
                break :new std.fmt.parseInt(usize, string, 10) catch unreachable;
            } else if (std.mem.indexOfScalar(u8, token, '/')) |i| {
                const div = std.fmt.parseInt(usize, token[i + 1 .. token.len - 1], 10) catch unreachable;
                break :new @divFloor(number, div);
            } else if (std.mem.indexOfScalar(u8, token, '*')) |i| {
                const mul = std.fmt.parseInt(usize, token[i + 1 .. token.len - 1], 10) catch unreachable;
                break :new number * mul;
            } else {
                var buf: [128]u8 = undefined;
                const string = std.mem.print(&buf, "{d}", .{number}) catch unreachable;
                @memcpy(buf[string.len..][0 .. token.len - 2], token[1 .. token.len - 1]);
                break :new std.fmt.parseInt(usize, buf[0 .. string.len + token.len - 2], 10) catch unreachable;
            }
        };
        const ret = try map.getOrPut(gpa, new);
        if (ret.found_existing and ret.value_ptr.step <= step + 1) continue; // faster to get here some other way
        ret.value_ptr.* = .{ .alive = true, .step = step + 1 };
        // std.log.debug("adding new entry: {d} (path: {d}) for input: {d}", .{ new, step + 1, number });
    }
}

pub fn process(gpa: std.mem.Allocator, input: []const u8) !usize {
    var map: Map = .empty;
    defer map.deinit(gpa);

    try map.put(gpa, 0, .{ .alive = true, .step = 0 });
    var round: u7 = 0;
    add: while (round < 3) {
        // std.log.debug("round: {d}", .{round});
        var it = map.iterator();
        while (it.next()) |entry| {
            if (!entry.value_ptr.alive or entry.value_ptr.step != round) continue;
            entry.value_ptr.alive = false;
            try append(&map, gpa, entry.key_ptr.*, entry.value_ptr.step, input);
            continue :add;
        } else {
            round += 1;
        }
    }
    var ret: usize = 0;
    for (map.keys()) |key| {
        // std.log.debug("{d}", .{key});
        ret += key;
    }
    return ret;
}

test process {
    const input = "[9] [*9] [/2] [1->9] [oct] [bksp]";
    const output = try process(std.testing.allocator, input);
    try std.testing.expectEqual(4268, output);
}
