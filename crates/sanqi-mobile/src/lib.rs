pub mod api;
// The bridge generator emits lint names newer than our minimum Rust version.
#[allow(unknown_lints, clippy::unwrap_used)]
mod frb_generated;
