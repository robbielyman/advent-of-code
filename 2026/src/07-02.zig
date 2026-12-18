const std = @import("std");

const Coordinate = bitpack struct {
    x: f32,
    y: f32,

    const zero: Coordinate = .{ .x = 0, .y = 0 };

    /// returns m * x + y
    fn mulAdd(x: Coordinate, m: i32, y: Coordinate) Coordinate {
        return .{
            .x = @mulAdd(f32, @floatFromInt(m), x.x, y.x),
            .y = @mulAdd(f32, @floatFromInt(m), x.y, y.y),
        };
    }

    fn divExact(x: Coordinate, d: i32) !Coordinate {
        return .{
            .x = x.x / @as(f32, @floatFromInt(d)),
            .y = x.y / @as(f32, @floatFromInt(d)),
        };
    }
};

const Equation = struct {
    variables: []Variable,
    equals: Coordinate,

    const zero: Equation = .{ .variables = &.{}, .equals = .zero };

    fn sort(eq: Equation) void {
        std.mem.sort(Variable, eq.variables, {}, struct {
            fn lessThan(_: void, a: Variable, b: Variable) bool {
                return a.id < b.id;
            }
        }.lessThan);
    }

    fn divExact(x: *Equation, d: i16) !void {
        if (d == 1) return;
        x.equals = try .divExact(x.equals, d);
        for (x.variables) |*variable| variable.coeff = @divExact(variable.coeff, d);
    }

    fn mulAdd(x: Equation, m: i16, y: Equation, gpa: std.mem.Allocator) !Equation {
        std.debug.assert(m != 0);
        var variables: std.ArrayList(Variable) = .empty;
        defer variables.deinit(gpa);
        var j: usize = 0;
        for (x.variables) |x_i| {
            while (j < y.variables.len and y.variables[j].id <= x_i.id) : (j += 1) {
                if (y.variables[j].id == x_i.id) {
                    const coeff = x_i.coeff * m + y.variables[j].coeff;
                    if (coeff != 0) // avoid creating needless entries
                        try variables.append(gpa, .{ .id = x_i.id, .coeff = coeff });
                    j += 1;
                    break;
                }
                try variables.append(gpa, y.variables[j]);
            } else try variables.append(gpa, .{ .id = x_i.id, .coeff = x_i.coeff * m });
        }
        if (j < y.variables.len) for (y.variables[j..]) |y_i| {
            try variables.append(gpa, y_i);
        };
        return .{
            .variables = try variables.toOwnedSlice(gpa),
            .equals = .mulAdd(x.equals, m, y.equals),
        };
    }

    test mulAdd {
        const x: []const Variable = &.{
            .{ .id = 0, .coeff = 1 },
            .{ .id = 3, .coeff = 2 },
            .{ .id = 5, .coeff = 3 },
        };

        const y: []const Variable = &.{
            .{ .id = 0, .coeff = 3 },
            .{ .id = 1, .coeff = 1 },
            .{ .id = 4, .coeff = 3 },
            .{ .id = 5, .coeff = 6 },
            .{ .id = 6, .coeff = 7 },
        };
        const @"-2x + y": []const Variable = &.{
            .{ .id = 0, .coeff = 1 },
            .{ .id = 1, .coeff = 1 },
            .{ .id = 3, .coeff = -4 },
            .{ .id = 4, .coeff = 3 },
            .{ .id = 6, .coeff = 7 },
        };
        const z: Equation = try .mulAdd(
            .{ .variables = @constCast(x), .equals = .zero },
            -2,
            .{ .variables = @constCast(y), .equals = .zero },
            std.testing.allocator,
        );
        defer std.testing.allocator.free(z.variables);
        try std.testing.expectEqualSlices(Variable, @"-2x + y", z.variables);
    }

    fn coefficient(eq: Equation, of: u16) i16 {
        var i: usize = 0;
        while (i < eq.variables.len and eq.variables[i].id <= of) : (i += 1) {
            if (eq.variables[i].id == of) return eq.variables[i].coeff;
        }
        return 0;
    }

    const Variable = struct {
        id: u16,
        coeff: i16,
    };
};

comptime {
    _ = Equation;
}

fn rowReduce(matrix: []Equation, gpa: std.mem.Allocator) !void {
    var pivots: std.ArrayList(u16) = .empty;
    defer pivots.deinit(gpa);
    var nonzeroes: usize = matrix.len;

    while (pivots.items.len < nonzeroes) {
        const pivot: u16, const i = pivot: { // find a pivot
            // because we remove all instances of pivot below us in the next step,
            // we don't need to check that it is not already a pivot
            for (matrix[pivots.items.len..nonzeroes], pivots.items.len..) |*eqn, i| {
                loop: for (eqn.variables) |variable|
                    for (eqn.variables) |other| {
                        if (@mod(other.coeff, variable.coeff) != 0) continue :loop;
                    } else {
                        try eqn.divExact(variable.coeff);
                        break :pivot .{ variable.id, i };
                    };
            }
            @panic("no pivot!");
        };
        if (i != pivots.items.len) {
            std.mem.swap(Equation, &matrix[pivots.items.len], &matrix[i]);
        }
        const pivot_eq = matrix[pivots.items.len]; // this is x
        try pivots.append(gpa, pivot);
        var curr = matrix.ptr + pivots.items.len;
        while (@intFromPtr(curr) < @intFromPtr(matrix.ptr + nonzeroes)) {
            const coeff = curr[0].coefficient(pivot);
            if (coeff != 0) {
                const old = curr[0];
                // this does y = y - coeff * x
                const new: Equation = try .mulAdd(pivot_eq, -coeff, old, gpa);
                gpa.free(old.variables);
                curr[0] = new;
                if (new.variables.len == 0) {
                    // move the new y to the end
                    nonzeroes -= 1;
                    std.mem.swap(Equation, &curr[0], &matrix[nonzeroes]);
                    continue;
                }
            }
            curr += 1;
        }
    }
    // std.debug.print("pivots: {any}\n\n", .{pivots.items});

    // the matrix is now in row-echelon form. let's reduce it
    for (0..pivots.items.len) |n| {
        const i = pivots.items.len - 1 - n;
        const pivot = pivots.items[i];
        for (0..i) |j| {
            const coeff = matrix[j].coefficient(pivot);
            if (coeff != 0) {
                // this does y = y - coeff * x
                const new: Equation = try .mulAdd(matrix[i], -coeff, matrix[j], gpa);
                gpa.free(matrix[j].variables);
                matrix[j] = new;
            }
        }
    }
}

const Names = struct {
    map: std.array_hash_map.String(u16),
    counter: u16,

    const empty: Names = .{ .map = .empty, .counter = 0 };

    fn deinit(eq: *Names, gpa: std.mem.Allocator) void {
        eq.map.deinit(gpa);
        eq.* = undefined;
    }

    fn name(names: Names, of: u16) []const u8 {
        return names.map.keys()[of];
    }

    fn add(eq: *Names, gpa: std.mem.Allocator, key: []const u8) !u16 {
        const gop = try eq.map.getOrPut(gpa, key);
        if (gop.found_existing) return gop.value_ptr.*;
        const ret = eq.counter;
        gop.value_ptr.* = ret;
        eq.counter += 1;
        return ret;
    }
};

pub const process = processFn("X");

pub fn processFn(comptime find: []const u8) fn (std.mem.Allocator, []const u8) anyerror!Coordinate {
    return struct {
        fn inner(gpa: std.mem.Allocator, input: []const u8) !Coordinate {
            var map: std.ArrayList(Equation) = .empty;
            defer map.deinit(gpa);
            defer for (map.items) |eqn| gpa.free(eqn.variables);

            var names: Names = .empty;
            defer names.deinit(gpa);

            var it = std.mem.tokenizeScalar(u8, input, '\n');
            while (it.next()) |line| {
                if (std.mem.indexOf(u8, line, " is at ")) |div| {
                    const comma = std.mem.indexOfScalar(u8, line, ',').?;
                    const coord: Coordinate = .{
                        .x = @floatFromInt(std.fmt.parseInt(i32, line[div + 7 .. comma], 10) catch unreachable),
                        .y = @floatFromInt(std.fmt.parseInt(i32, line[comma + 1 ..], 10) catch unreachable),
                    };
                    const id = try names.add(gpa, line[0..div]);

                    try map.append(gpa, .{
                        .variables = try gpa.dupe(Equation.Variable, &.{.{ .id = id, .coeff = 1 }}),
                        .equals = coord,
                    });
                } else if (std.mem.indexOf(u8, line, " from ")) |div| {
                    const end = std.mem.indexOfScalar(u8, line, ' ').?;
                    const left = try names.add(gpa, line[0..end]);
                    const right = try names.add(gpa, line[div + 6 ..]);
                    const comma = std.mem.indexOfScalar(u8, line, ',').?;
                    const diff: Coordinate = .{
                        .x = @floatFromInt(std.fmt.parseInt(i32, line[end + 4 .. comma], 10) catch unreachable),
                        .y = @floatFromInt(std.fmt.parseInt(i32, line[comma + 1 .. div], 10) catch unreachable),
                    };

                    const eq: Equation = .{
                        .variables = try gpa.dupe(Equation.Variable, &.{
                            .{ .id = left, .coeff = 1 },
                            .{ .id = right, .coeff = -1 },
                        }),
                        .equals = diff,
                    };
                    eq.sort();
                    try map.append(gpa, eq);
                } else if (std.mem.indexOf(u8, line, " is between ")) |div| {
                    const end = std.mem.indexOf(u8, line, " and ").?;
                    const one = try names.add(gpa, line[0..div]);
                    const two = try names.add(gpa, line[div + " is between ".len .. end]);
                    const three = try names.add(gpa, line[end + 5 ..]);

                    const eq: Equation = .{
                        .variables = try gpa.dupe(Equation.Variable, &.{
                            .{ .id = one, .coeff = -2 },
                            .{ .id = two, .coeff = 1 },
                            .{ .id = three, .coeff = 1 },
                        }),
                        .equals = .zero,
                    };
                    eq.sort();
                    try map.append(gpa, eq);
                } else unreachable;
            }

            try rowReduce(map.items, gpa);

            // for (map.items) |eqn| {
            //     for (eqn.variables[0 .. eqn.variables.len - 1]) |variable| {
            //         const name = names.name(variable.id);
            //         if (variable.coeff != 1)
            //             std.debug.print("{d} * {s} + ", .{ variable.coeff, name })
            //         else
            //             std.debug.print("{s} + ", .{name});
            //     }
            //     const variable = eqn.variables[eqn.variables.len - 1];
            //     const name = names.name(variable.id);
            //     if (variable.coeff != 1)
            //         std.debug.print("{d} * {s} = {any}\n", .{ variable.coeff, name, eqn.equals })
            //     else
            //         std.debug.print("{s} = {any}\n", .{ name, eqn.equals });
            // }

            const id = names.map.get(find).?;
            for (map.items) |eqn| {
                if (eqn.variables.len == 1 and eqn.coefficient(id) == 1) return eqn.equals;
            }
            unreachable;
        }
    }.inner;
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
    const testFn = processFn("SHOVEL");
    const shovel: Coordinate = .{
        .x = 10185,
        .y = 13797,
    };
    const actual = try testFn(std.testing.allocator, input);
    try std.testing.expectEqualDeep(shovel, actual);
}
