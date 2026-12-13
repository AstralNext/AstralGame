use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};

use super::logging::emit_core_log;
use super::{parse_instance_id, MANAGER};

/// Android VpnService 把 TUN fd detach 后交给 Rust，fd 的所有权随之转移。
///
/// EasyTier 创建移动端 TUN 时使用 `close_fd_on_drop(false)`，销毁实例不会关闭 fd；
/// 若这里不显式关闭，退出房间后系统 VPN 会一直保持连接。
fn tun_fds() -> &'static Mutex<HashMap<String, i32>> {
    static TUN_FDS: OnceLock<Mutex<HashMap<String, i32>>> = OnceLock::new();
    TUN_FDS.get_or_init(|| Mutex::new(HashMap::new()))
}

#[cfg(unix)]
fn close_raw_fd(fd: i32) {
    use std::os::fd::FromRawFd;
    if fd < 0 {
        return;
    }
    // SAFETY: fd 由 set_tun_fd 从 Dart 转移而来，只会在这里关闭一次。
    unsafe {
        drop(std::os::fd::OwnedFd::from_raw_fd(fd));
    }
}

#[cfg(not(unix))]
fn close_raw_fd(_fd: i32) {}

pub(super) fn remember_tun_fd(instance_id: &str, fd: i32) {
    let Ok(mut fds) = tun_fds().lock() else {
        return;
    };
    if let Some(old) = fds.insert(instance_id.to_owned(), fd) {
        if old != fd {
            close_raw_fd(old);
        }
    }
}

pub(super) fn forget_tun_fd(instance_id: &str) {
    let fd = tun_fds()
        .lock()
        .ok()
        .and_then(|mut fds| fds.remove(instance_id));
    if let Some(fd) = fd {
        close_raw_fd(fd);
        emit_core_log(instance_id, &format!("closed TUN fd {fd}"));
    }
}

pub async fn set_tun_fd(instance_id: String, fd: i32) -> Result<(), String> {
    let id = parse_instance_id(&instance_id)?;
    MANAGER
        .attach_tun_fd(id, fd)
        .map_err(|e| format!("set_tun_fd failed: {}", e))?;
    remember_tun_fd(&instance_id, fd);
    Ok(())
}
