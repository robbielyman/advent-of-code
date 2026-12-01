const solution = @import("solution");
const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const io = init.io;

    const arg = try init.minimal.args.toSlice(init.arena.allocator());

    const cwd = std.Io.Dir.cwd();
    const file = try cwd.openFile(io, arg[1], .{});
    defer file.close(io);

    var in_buf: [1024]u8 = undefined;
    var reader = file.reader(io, &in_buf);
    const input = try reader.interface.allocRemaining(allocator, .unlimited);
    defer allocator.free(input);

    const clock: std.Io.Clock = .cpu_process;
    const then = clock.now(io);
    const output = try solution.process(allocator, input);
    const now = clock.now(io);

    var buf: [2048]u8 = undefined;
    var bw = std.Io.File.stdout().writer(io, &buf);
    const stdout = &bw.interface;

    if (@typeInfo(@TypeOf(output)) == .array)
        try stdout.print("{s}\n", .{&output})
    else
        try stdout.print("{any}\n", .{output});
    try stdout.print("time elapsed: {}us\n", .{then.durationTo(now).toMicroseconds()});
    try bw.end();
}

pub const std_options: std.Options = if (@hasDecl(solution, "std_options")) solution.std_options else .{};
