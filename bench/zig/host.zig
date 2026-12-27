const c = @cImport({
    @cInclude("cpp_lib.h");
});

export fn host_step(x: u64) callconv(.C) u64 {
    return x *% 3 +% 1;
}

export fn host_native(n: u64) callconv(.C) u64 {
    var x: u64 = 1;
    var sum: u64 = 0;
    var i: u64 = 0;
    while (i < n) : (i += 1) {
        x = (x *% 1103515245 +% 12345) & 2147483647;
        sum += x & 255;
    }
    return sum;
}

export fn host_bench_h2c(n: u64) callconv(.C) u64 {
    var x: u64 = 1;
    var sum: u64 = 0;
    var i: u64 = 0;
    while (i < n) : (i += 1) {
        x = c.cpp_step(x);
        sum += x;
    }
    return sum;
}
