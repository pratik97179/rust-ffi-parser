//! C interface called from Dart.
//!
//! Rust owns every buffer it returns. The caller must pass the result to
//! [`jb_free`] exactly once after a successful call.

mod device;
mod encode;
mod memory;

use std::panic::{UnwindSafe, catch_unwind};
use std::sync::OnceLock;
use std::time::Instant;

use memory::JbMemory;

pub const STATUS_OK: i32 = 0;
pub const STATUS_INVALID_ARGUMENT: i32 = 1;
pub const STATUS_PANIC: i32 = 2;
pub const STATUS_OUT_OF_MEMORY: i32 = 3;
pub const STATUS_INVALID_JSON: i32 = 4;

/// A buffer owned by Rust. `data` is null when there is nothing to free.
/// `error_offset` is set only with [`STATUS_INVALID_JSON`], and the three times
/// only after a timed call.
#[repr(C)]
#[derive(Debug)]
pub struct JbResult {
    pub data: *mut u8,
    pub len: usize,
    pub capacity: usize,
    pub error_offset: usize,
    pub parse_ns: u64,
    pub encode_ns: u64,
    pub drop_ns: u64,
}

impl JbResult {
    const EMPTY: Self = Self {
        data: std::ptr::null_mut(),
        len: 0,
        capacity: 0,
        error_offset: 0,
        parse_ns: 0,
        encode_ns: 0,
        drop_ns: 0,
    };

    fn from_vec(bytes: Vec<u8>) -> Self {
        let mut bytes = std::mem::ManuallyDrop::new(bytes);
        Self {
            data: bytes.as_mut_ptr(),
            len: bytes.len(),
            capacity: bytes.capacity(),
            ..Self::EMPTY
        }
    }
}

/// Turns a panic into a status code, because unwinding into Dart would abort.
fn guard(body: impl FnOnce() -> i32 + UnwindSafe) -> i32 {
    catch_unwind(body).unwrap_or(STATUS_PANIC)
}

/// Nanoseconds from a monotonic clock shared by every isolate in the process.
/// The origin is the first call.
#[unsafe(no_mangle)]
pub extern "C" fn jb_now_ns() -> u64 {
    static ORIGIN: OnceLock<Instant> = OnceLock::new();
    ORIGIN.get_or_init(Instant::now).elapsed().as_nanos() as u64
}

/// Parses `input` as JSON and describes the encoded document in `out`. The
/// format is defined in `encode.rs`. The clock is read only when `timed`.
///
/// # Safety
/// `input` must be readable for `len` bytes, or may be null when `len` is 0.
/// `out` must be null or valid for writing one `JbResult`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn jb_decode(
    input: *const u8,
    len: usize,
    timed: bool,
    out: *mut JbResult,
) -> i32 {
    if out.is_null() {
        return STATUS_INVALID_ARGUMENT;
    }
    // SAFETY: `out` is non-null and the caller guarantees it is writable.
    unsafe { out.write(JbResult::EMPTY) };
    // The encoded buffer stores sizes as `u32`.
    if (input.is_null() && len != 0) || u32::try_from(len).is_err() {
        return STATUS_INVALID_ARGUMENT;
    }
    guard(move || {
        let text: &[u8] = if len == 0 {
            &[]
        } else {
            // SAFETY: `input` is non-null and readable for `len` bytes.
            unsafe { std::slice::from_raw_parts(input, len) }
        };
        let now = || if timed { jb_now_ns() } else { 0 };
        let started = now();
        let (status, result) = match serde_json::from_slice(text) {
            Ok(value) => {
                let parsed = now();
                let mut bytes = Vec::new();
                if bytes.try_reserve(len).is_err() {
                    return STATUS_OUT_OF_MEMORY;
                }
                encode::encode(&value, &mut bytes);
                let encoded = now();
                drop(value);
                let result = JbResult {
                    parse_ns: parsed - started,
                    encode_ns: encoded - parsed,
                    drop_ns: now() - encoded,
                    ..JbResult::from_vec(bytes)
                };
                (STATUS_OK, result)
            }
            Err(error) => {
                let error_offset = offset_of(&error, text);
                let result = JbResult {
                    error_offset,
                    ..JbResult::EMPTY
                };
                (STATUS_INVALID_JSON, result)
            }
        };
        // SAFETY: checked above.
        unsafe { out.write(result) };
        status
    })
}

/// Turns the line and column of a parser error into a byte offset.
fn offset_of(error: &serde_json::Error, text: &[u8]) -> usize {
    let line_start: usize = text
        .split_inclusive(|byte| *byte == b'\n')
        .take(error.line().saturating_sub(1))
        .map(<[u8]>::len)
        .sum();
    (line_start + error.column().saturating_sub(1)).min(text.len())
}

/// Releases a buffer returned by this library and clears `result`, so a
/// repeated call does nothing.
///
/// # Safety
/// `result` must be null or point to a `JbResult` filled in by this library.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn jb_free(result: *mut JbResult) {
    if result.is_null() {
        return;
    }
    // SAFETY: `result` is non-null and was filled in by this library.
    let owned = unsafe { result.replace(JbResult::EMPTY) };
    if !owned.data.is_null() {
        // SAFETY: these parts came from a `Vec<u8>` in `JbResult::from_vec`.
        drop(unsafe { Vec::from_raw_parts(owned.data, owned.len, owned.capacity) });
    }
}

/// Panics on purpose, to prove that panics are contained in a release build.
#[unsafe(no_mangle)]
pub extern "C" fn jb_panic_probe() -> i32 {
    guard(|| panic!("deliberate panic from jb_panic_probe"))
}

/// Reads the memory of the process into `process`, and the bytes held by Rust
/// into `rust`. Returns 0 when nothing could be read, 1 when only the process
/// was read and 2 when this build also counts Rust allocations.
///
/// # Safety
/// Both pointers must be valid for writing one `JbMemory`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn jb_memory(process: *mut JbMemory, rust: *mut JbMemory) -> i32 {
    let Some(reading) = memory::process() else {
        return 0;
    };
    // SAFETY: the caller guarantees that both pointers are writable.
    unsafe {
        process.write(reading);
        rust.write(memory::rust().unwrap_or_default());
    }
    if memory::rust().is_some() { 2 } else { 1 }
}

/// Starts new peaks. Returns whether the peak of the process could be reset.
#[unsafe(no_mangle)]
pub extern "C" fn jb_reset_memory_peaks() -> bool {
    memory::reset_rust_peak();
    memory::reset_process_peak()
}

/// Fills and releases a block of `len` bytes, to prove that the memory readings
/// notice it.
#[unsafe(no_mangle)]
pub extern "C" fn jb_memory_probe(len: usize) -> i32 {
    guard(move || {
        std::hint::black_box(vec![1u8; len]);
        STATUS_OK
    })
}

/// See [`device::thermal_state`].
#[unsafe(no_mangle)]
pub extern "C" fn jb_thermal_state() -> i32 {
    device::thermal_state()
}

/// See [`device::low_power_mode`].
#[unsafe(no_mangle)]
pub extern "C" fn jb_low_power_mode() -> i32 {
    device::low_power_mode()
}
