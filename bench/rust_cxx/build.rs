fn main() {
    cxx_build::bridge("src/main.rs")
        .file("src/cpp_lib.cpp")
        .file("src/harness.cpp")
        .include("src")
        .define("CXX_BRIDGE", None)
        .define("USE_CXX_BRIDGE", None)
        .flag_if_supported("/O2")
        .flag_if_supported("-std=c++17")
        .compile("bench_cpp");
    println!("cargo:rerun-if-changed=src/cpp_lib.h");
    println!("cargo:rerun-if-changed=src/cpp_lib.cpp");
    println!("cargo:rerun-if-changed=src/harness.cpp");
}
