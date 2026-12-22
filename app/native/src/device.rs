//! Conditions of the phone that can change a measurement.

/// Heat from 0 (nominal) to 3 (critical), or -1 when the system does not say.
/// The launcher reads this value itself on Android.
pub fn thermal_state() -> i32 {
    #[cfg(target_vendor = "apple")]
    return apple::process_info(c"thermalState") as i32;
    #[cfg(not(target_vendor = "apple"))]
    -1
}

/// 1 when the system saves power, 0 when it does not, or -1 when unknown.
pub fn low_power_mode() -> i32 {
    #[cfg(target_vendor = "apple")]
    // Only the lowest byte of a returned BOOL is defined.
    return i32::from(apple::process_info(c"isLowPowerModeEnabled") as u8);
    #[cfg(not(target_vendor = "apple"))]
    -1
}

#[cfg(target_vendor = "apple")]
mod apple {
    use std::ffi::{CStr, c_char, c_void};

    #[link(name = "Foundation", kind = "framework")]
    unsafe extern "C" {}

    #[link(name = "objc")]
    unsafe extern "C" {
        fn objc_getClass(name: *const c_char) -> *mut c_void;
        fn sel_registerName(name: *const c_char) -> *mut c_void;
        fn objc_msgSend(receiver: *mut c_void, selector: *mut c_void) -> isize;
    }

    /// Reads an integer property of `NSProcessInfo.processInfo`.
    pub fn process_info(property: &CStr) -> isize {
        // SAFETY: the class and both properties exist on every supported
        // system. All three messages take no arguments and return at most one
        // register. The process info object is never released.
        unsafe {
            let class = objc_getClass(c"NSProcessInfo".as_ptr());
            let info = objc_msgSend(class, sel_registerName(c"processInfo".as_ptr()));
            objc_msgSend(info as *mut c_void, sel_registerName(property.as_ptr()))
        }
    }
}
