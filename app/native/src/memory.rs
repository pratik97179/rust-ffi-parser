//! Memory readings for the whole process, and an optional count of the bytes
//! held by Rust.
//!
//! Counting changes the cost of every allocation. It is compiled only with the
//! `count-allocations` feature, and such a build never supplies timings.

/// Bytes in use, and the most that was in use.
#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct JbMemory {
    pub current: u64,
    pub peak: u64,
}

/// Physical footprint on Apple systems and resident memory on Android. The two
/// are not comparable with each other.
pub fn process() -> Option<JbMemory> {
    platform::process()
}

/// Starts a new peak where the system allows it. Apple systems keep the peak
/// since launch, so a reading only counts there if the peak rose.
pub fn reset_process_peak() -> bool {
    platform::reset_peak()
}

#[cfg(target_vendor = "apple")]
mod platform {
    use super::JbMemory;

    const TASK_VM_INFO: u32 = 22;

    /// The third revision of `task_vm_info_data_t` in `mach/task_info.h`. The
    /// kernel leaves the peak out when a smaller structure is passed.
    #[repr(C, packed(4))]
    struct TaskVmInfo {
        before_footprint: [u32; 36],
        footprint: u64,
        address_range: [u64; 2],
        footprint_peak: i64,
        after_peak: [u32; 40],
    }

    unsafe extern "C" {
        static mach_task_self_: u32;
        fn task_info(task: u32, flavor: u32, info: *mut TaskVmInfo, count: *mut u32) -> i32;
    }

    pub fn process() -> Option<JbMemory> {
        const COUNT: u32 = (size_of::<TaskVmInfo>() / size_of::<u32>()) as u32;
        let mut info = std::mem::MaybeUninit::<TaskVmInfo>::zeroed();
        let mut count = COUNT;
        // SAFETY: `count` tells the kernel how much of `info` it may fill.
        let status =
            unsafe { task_info(mach_task_self_, TASK_VM_INFO, info.as_mut_ptr(), &mut count) };
        if status != 0 || count < COUNT {
            return None;
        }
        // SAFETY: every bit pattern is valid, and the memory was zeroed.
        let info = unsafe { info.assume_init() };
        Some(JbMemory {
            current: info.footprint,
            peak: u64::try_from(info.footprint_peak).ok()?,
        })
    }

    pub fn reset_peak() -> bool {
        false
    }
}

#[cfg(target_os = "android")]
mod platform {
    use super::JbMemory;

    pub fn process() -> Option<JbMemory> {
        let status = std::fs::read_to_string("/proc/self/status").ok()?;
        let bytes = |name: &str| -> Option<u64> {
            let line = status.lines().find_map(|line| line.strip_prefix(name))?;
            let kilobytes: u64 = line.trim().strip_suffix(" kB")?.trim().parse().ok()?;
            Some(kilobytes * 1024)
        };
        Some(JbMemory {
            current: bytes("VmRSS:")?,
            peak: bytes("VmHWM:")?,
        })
    }

    pub fn reset_peak() -> bool {
        std::fs::write("/proc/self/clear_refs", "5").is_ok()
    }
}

/// Bytes held by Rust, or `None` when this build does not count them.
pub fn rust() -> Option<JbMemory> {
    #[cfg(feature = "count-allocations")]
    return Some(counting::read());
    #[cfg(not(feature = "count-allocations"))]
    None
}

pub fn reset_rust_peak() {
    #[cfg(feature = "count-allocations")]
    counting::reset_peak();
}

#[cfg(feature = "count-allocations")]
mod counting {
    use super::JbMemory;
    use std::alloc::{GlobalAlloc, Layout, System};
    use std::sync::atomic::{AtomicUsize, Ordering::Relaxed};

    static CURRENT: AtomicUsize = AtomicUsize::new(0);
    static PEAK: AtomicUsize = AtomicUsize::new(0);

    struct Counting;

    #[global_allocator]
    static ALLOCATOR: Counting = Counting;

    fn grew(size: usize) {
        PEAK.fetch_max(CURRENT.fetch_add(size, Relaxed) + size, Relaxed);
    }

    // SAFETY: every call is passed on to the system allocator unchanged.
    unsafe impl GlobalAlloc for Counting {
        unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
            // SAFETY: the caller upholds the contract of `alloc`.
            let memory = unsafe { System.alloc(layout) };
            if !memory.is_null() {
                grew(layout.size());
            }
            memory
        }

        unsafe fn dealloc(&self, memory: *mut u8, layout: Layout) {
            // SAFETY: the caller upholds the contract of `dealloc`.
            unsafe { System.dealloc(memory, layout) };
            CURRENT.fetch_sub(layout.size(), Relaxed);
        }

        unsafe fn realloc(&self, memory: *mut u8, layout: Layout, size: usize) -> *mut u8 {
            // SAFETY: the caller upholds the contract of `realloc`.
            let moved = unsafe { System.realloc(memory, layout, size) };
            if !moved.is_null() {
                // Counted as if both blocks existed at once, which is what
                // happens when the block has to move.
                grew(size);
                CURRENT.fetch_sub(layout.size(), Relaxed);
            }
            moved
        }
    }

    pub fn read() -> JbMemory {
        JbMemory {
            current: CURRENT.load(Relaxed) as u64,
            peak: PEAK.load(Relaxed) as u64,
        }
    }

    pub fn reset_peak() {
        PEAK.store(CURRENT.load(Relaxed), Relaxed);
    }
}
