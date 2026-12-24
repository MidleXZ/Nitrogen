fn main() {
    cxx_build::bridge("src/lib.rs")
        .std("c++20")
        .compile("nitrogen-bridge");
    println!("cargo:rerun-if-changed=src/lib.rs");
    println!("cargo:rerun-if-env-changed=NITROGEN_INCLUDE");
    if let Ok(dest) = std::env::var("NITROGEN_INCLUDE") {
        let header = std::path::PathBuf::from(std::env::var_os("OUT_DIR").unwrap())
            .join("cxxbridge/include/nitrogen/src/lib.rs.h");
        std::fs::create_dir_all(&dest).unwrap();
        std::fs::copy(header, std::path::Path::new(&dest).join("core.h")).unwrap();
    }
}
