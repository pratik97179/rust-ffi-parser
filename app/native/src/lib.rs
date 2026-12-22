//! C interface called from Dart.
//!
//! Rust owns every buffer it returns. The caller must pass the result to
//! [`jb_free`] exactly once after a successful call.

use std::panic::{UnwindSafe, catch_unwind};
use std::sync::OnceLock;
use std::time::Instant;

pub const STATUS_OK: i32 = 0;
pub const STATUS_INVALID_ARGUMENT: i32 = 1;
pub const STATUS_PANIC: i32 = 2;
pub const STATUS_OUT_OF_MEMORY: i32 = 3;

/// A buffer owned by Rust. `data` is null when there is nothing to free.
#[repr(C)]
#[derive(Debug)]
pub struct JbResult {
    pub data: *mut u8,
    pub len: usize,
    pub capacity: usize,
}

impl JbResult {
    const EMPTY: Self = Self {
        data: std::ptr::null_mut(),
        len: 0,
        capacity: 0,
    };

    fn from_vec(bytes: Vec<u8>) -> Self {
        let mut bytes = std::mem::ManuallyDrop::new(bytes);
        Self {
            data: bytes.as_mut_ptr(),
            len: bytes.len(),
            capacity: bytes.capacity(),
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

/// Copies `input` into a new Rust buffer and describes it in `out`.
///
/// # Safety
/// `input` must be readable for `len` bytes, or may be null when `len` is 0.
/// `out` must be null or valid for writing one `JbResult`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn jb_echo(input: *const u8, len: usize, out: *mut JbResult) -> i32 {
    if out.is_null() {
        return STATUS_INVALID_ARGUMENT;
    }
    // SAFETY: `out` is non-null and the caller guarantees it is writable.
    unsafe { out.write(JbResult::EMPTY) };
    if input.is_null() && len != 0 {
        return STATUS_INVALID_ARGUMENT;
    }
    guard(move || {
        let mut bytes = Vec::new();
        if bytes.try_reserve_exact(len).is_err() {
            return STATUS_OUT_OF_MEMORY;
        }
        if len != 0 {
            // SAFETY: `input` is non-null and readable for `len` bytes.
            bytes.extend_from_slice(unsafe { std::slice::from_raw_parts(input, len) });
        }
        // SAFETY: checked above.
        unsafe { out.write(JbResult::from_vec(bytes)) };
        STATUS_OK
    })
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

#[cfg(test)]
mod tests {
    use super::*;

    fn echo(input: &[u8]) -> Vec<u8> {
        let mut out = JbResult::EMPTY;
        // SAFETY: the pointers come from live Rust values.
        unsafe {
            assert_eq!(jb_echo(input.as_ptr(), input.len(), &mut out), STATUS_OK);
            let copy = std::slice::from_raw_parts(out.data, out.len).to_vec();
            jb_free(&mut out);
            assert!(out.data.is_null());
            jb_free(&mut out);
            copy
        }
    }

    #[test]
    fn echo_preserves_bytes() {
        let large: Vec<u8> = (0..16 * 1024 * 1024).map(|i| (i % 251) as u8).collect();
        assert_eq!(echo(&[]), Vec::<u8>::new());
        assert_eq!(echo(&large), large);
    }

    #[test]
    fn invalid_arguments_are_rejected() {
        let mut out = JbResult::EMPTY;
        // SAFETY: null pointers are part of the documented contract.
        unsafe {
            assert_eq!(
                jb_echo(std::ptr::null(), 1, &mut out),
                STATUS_INVALID_ARGUMENT
            );
            assert_eq!(
                jb_echo(std::ptr::null(), 0, std::ptr::null_mut()),
                STATUS_INVALID_ARGUMENT
            );
            assert_eq!(jb_echo(std::ptr::null(), 0, &mut out), STATUS_OK);
            jb_free(&mut out);
            jb_free(std::ptr::null_mut());
        }
    }

    #[test]
    fn panic_becomes_a_status() {
        assert_eq!(jb_panic_probe(), STATUS_PANIC);
    }

    #[test]
    fn clock_does_not_go_backwards() {
        let mut previous = jb_now_ns();
        for _ in 0..10_000 {
            let now = jb_now_ns();
            assert!(now >= previous);
            previous = now;
        }
    }
}
