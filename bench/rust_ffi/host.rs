#[no_mangle]
pub extern "C" fn host_step(x: u64) -> u64 {
    x.wrapping_mul(3).wrapping_add(1)
}

#[no_mangle]
pub extern "C" fn host_native(n: u64) -> u64 {
    let mut x: u64 = 1;
    let mut sum: u64 = 0;
    let mut i: u64 = 0;
    while i < n {
        x = (x.wrapping_mul(1103515245).wrapping_add(12345)) & 2147483647;
        sum += x & 255;
        i += 1;
    }
    sum
}

#[no_mangle]
pub extern "C" fn host_bench_h2c(n: u64) -> u64 {
    extern "C" {
        fn cpp_step(x: u64) -> u64;
    }
    let mut x: u64 = 1;
    let mut sum: u64 = 0;
    let mut i: u64 = 0;
    while i < n {
        x = unsafe { cpp_step(x) };
        sum += x;
        i += 1;
    }
    sum
}
