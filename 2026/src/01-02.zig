const std = @import("std");

pub fn process(gpa: std.mem.Allocator, input: []const u8) !u64 {
    var map: std.AutoArrayHashMapUnmanaged(u64, u64) = .empty;
    defer map.deinit(gpa);
    var it = std.mem.tokenizeScalar(u8, input, '\n');
    while (it.next()) |line| {
        const id = try std.fmt.parseInt(u64, line, 10);
        const res = try map.getOrPut(gpa, id);
        if (res.found_existing) res.value_ptr.* += 1 else res.value_ptr.* = 0;
    }

    const Context = struct {
        values: []const u64,

        pub fn lessThan(c: @This(), a: usize, b: usize) bool {
            return c.values[a] < c.values[b]; // we want smallest first
        }
    };
    const c: Context = .{ .values = map.values() };
    map.sort(c);

    var res: u64 = 1;
    for (map.keys()[0..3]) |key| res *= key;
    return res;
}

test process {
    const input =
        \\57
        \\57
        \\55
        \\57
        \\76
        \\78
        \\57
        \\45
        \\43
        \\78
        \\43
        \\76
        \\43
        \\78
        \\57
        \\45
        \\57
        \\76
        \\43
        \\43
        \\76
    ;
    const allocator = std.testing.allocator;
    const output = try process(allocator, input);
    try std.testing.expectEqual(193050, output);
}
