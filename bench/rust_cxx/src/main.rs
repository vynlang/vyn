#[cxx::bridge]
mod ffi {
    unsafe extern "C++" {
        include!("cpp_lib.h");
        fn cpp_step(x: u64) -> u64;
        fn cpp_native(n: u64) -> u64;
    }
    extern "Rust" {
        fn host_step(x: u64) -> u64;
        fn host_native(n: u64) -> u64;
        fn host_bench_h2c(n: u64) -> u64;
    }
}

fn host_step(x: u64) -> u64 {
    x.wrapping_mul(3).wrapping_add(1)
}

fn host_native(n: u64) -> u64 {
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

fn host_bench_h2c(n: u64) -> u64 {
    let mut x: u64 = 1;
    let mut sum: u64 = 0;
    let mut i: u64 = 0;
    while i < n {
        x = ffi::cpp_step(x);
        sum += x;
        i += 1;
    }
    sum
}

extern "C" {
    fn harness_run(native_n: u64, call_n: u64) -> i32;
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let native_n: u64 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(50000000);
    let call_n: u64 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(50000000);
    std::process::exit(unsafe { harness_run(native_n, call_n) });
}

