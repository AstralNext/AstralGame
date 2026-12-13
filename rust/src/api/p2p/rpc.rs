//! Astral application-level peer RPC bindings.
//!
//! Thin Dart-friendly wrappers around `easytier::peers::astral_app_rpc`. The
//! underlying RPC surface is intentionally tiny (Call / Notify / Ping) and
//! dispatches business flows by `channel` + opaque `payload` bytes; see
//! `easytier/src/proto/astral_rpc.proto` for the wire contract.
//!
//! Multi-instance: every method takes the instance UUID string so several
//! running networks can be addressed independently.

use easytier::peers::astral_app_rpc as app_rpc;

use crate::frb_generated::StreamSink;

use super::parse_instance_id;

/// Mirrors `easytier::peers::astral_app_rpc::status` so callers don't have to
/// pull the underlying crate just to read constants.
pub mod app_rpc_status {
    pub const OK: i32 = 0;
    pub const NO_SUBSCRIBER: i32 = -1;
    pub const REPLY_TIMEOUT: i32 = -2;
    pub const SERVICE_DROPPED: i32 = -3;
}

/// Result of [`app_call`] — directly maps `AppCallResponse` to a Dart record.
#[derive(Debug, Clone)]
pub struct AppCallResultC {
    pub status: i32,
    pub error_msg: String,
    pub payload: Vec<u8>,
}

/// Discriminator for [`AppInboundEventC`].
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AppInboundKindC {
    /// Request expecting a reply. Receiver MUST call [`app_call_reply`] with
    /// the carried `token`, otherwise the remote caller observes
    /// `app_rpc_status::REPLY_TIMEOUT` after the receiver-side timeout
    /// (default 30s, configured in EasyTier).
    Call,
    /// Fire-and-forget notification (the sender already received an RPC-layer
    /// ack; this event is informational on the receiver side). For `Notify`
    /// events `request_id` and `token` are always 0.
    Notify,
}

/// Inbound event delivered through [`subscribe_app_inbound`].
///
/// Modelled as a flat struct (rather than a Rust enum with payload variants)
/// so that the Dart binding stays a plain `dart class`, no `freezed` dep.
#[derive(Debug, Clone)]
pub struct AppInboundEventC {
    pub kind: AppInboundKindC,
    pub from_peer_id: u32,
    pub channel: String,
    /// `request_id` echoed from the caller (0 for `Notify`).
    pub request_id: u64,
    /// Reply correlation token (0 for `Notify`). Pass to [`app_call_reply`].
    pub token: u64,
    pub payload: Vec<u8>,
}

fn lookup_app_rpc(
    instance_id: &str,
) -> Result<std::sync::Arc<app_rpc::AstralAppRpcService>, String> {
    let id = parse_instance_id(instance_id)?;
    app_rpc::get_service(&id)
        .ok_or_else(|| format!("astral app rpc service not found for instance {}", id))
}

/// 等 `astral_app_rpc::install` 完成。仅在真正要用 App RPC 的 API 上等待，
/// 不阻塞 [`super::create_instance`]（Astral2 等客户端不依赖 peer RPC）。
async fn lookup_app_rpc_ready(
    instance_id: &str,
    timeout: std::time::Duration,
) -> Result<std::sync::Arc<app_rpc::AstralAppRpcService>, String> {
    let step = std::time::Duration::from_millis(50);
    let deadline = std::time::Instant::now() + timeout;
    loop {
        match lookup_app_rpc(instance_id) {
            Ok(svc) => return Ok(svc),
            Err(err) => {
                if std::time::Instant::now() >= deadline {
                    return Err(err);
                }
                tokio::time::sleep(step).await;
            }
        }
    }
}

/// Send a request-response RPC to `dst_peer_id` and await the typed reply.
///
/// 不要用 `RT.spawn(...).await` 把这次调用搬到 `RT` —— `RT` 既不是 FRB 的
/// runtime，也不是 EasyTier 每个 instance 自己的 runtime（见 `EasyTierLauncher::start`
/// 里的 `std::thread::spawn` + 独立 `tokio::runtime::Runtime`）。跨三个 runtime
/// 调度时，`tokio::time::timeout` 注册在 RT 的 timer driver、mpsc 唤醒发生在
/// EasyTier runtime、JoinHandle 唤醒落在 FRB executor，时序上很容易错过 wake，
/// 表现为 Dart 侧 `appCall` 永久 Pending、5s 超时也不触发。直接在 FRB executor
/// 上 `.await svc.call()` 反而是稳的（参考 commit a0fb25e）。
pub async fn app_call(
    instance_id: String,
    dst_peer_id: u32,
    channel: String,
    request_id: u64,
    payload: Vec<u8>,
    flags: u32,
    timeout_ms: i32,
) -> Result<AppCallResultC, String> {
    let svc = lookup_app_rpc_ready(&instance_id, std::time::Duration::from_secs(5)).await?;
    let resp = svc
        .call(dst_peer_id, channel, request_id, payload, flags, timeout_ms)
        .await
        .map_err(|e| e.to_string())?;
    Ok(AppCallResultC {
        status: resp.status,
        error_msg: resp.error_msg,
        payload: resp.payload,
    })
}

/// Send a fire-and-forget notification to `dst_peer_id`. The RPC ack is still
/// awaited so the caller can detect routing failures within `timeout_ms`.
pub async fn app_notify(
    instance_id: String,
    dst_peer_id: u32,
    channel: String,
    payload: Vec<u8>,
    timeout_ms: i32,
) -> Result<(), String> {
    let svc = lookup_app_rpc_ready(&instance_id, std::time::Duration::from_secs(5)).await?;
    svc.notify(dst_peer_id, channel, payload, timeout_ms)
        .await
        .map_err(|e| e.to_string())
}

/// Round-trip ping. Returns the measured RTT in milliseconds.
pub async fn peer_ping(
    instance_id: String,
    dst_peer_id: u32,
    timeout_ms: i32,
) -> Result<i64, String> {
    let svc = lookup_app_rpc_ready(&instance_id, std::time::Duration::from_secs(5)).await?;
    svc.ping(dst_peer_id, timeout_ms)
        .await
        .map_err(|e| e.to_string())
}

/// Stream inbound `Call` and `Notify` events from a running instance into
/// Dart. The future resolves once the EasyTier instance shuts down (the
/// underlying broadcast channel is closed); Dart can re-subscribe after a
/// subsequent `create_instance` call.
pub async fn subscribe_app_inbound(
    instance_id: String,
    sink: StreamSink<AppInboundEventC>,
) -> Result<(), String> {
    let svc = lookup_app_rpc_ready(&instance_id, std::time::Duration::from_secs(15)).await?;
    let mut rx = svc.subscribe_inbound();
    drop(svc);
    loop {
        match rx.recv().await {
            Ok(evt) => {
                let mapped = match evt {
                    app_rpc::AppInboundEvent::Call {
                        from_peer_id,
                        channel,
                        request_id,
                        token,
                        payload,
                    } => AppInboundEventC {
                        kind: AppInboundKindC::Call,
                        from_peer_id,
                        channel,
                        request_id,
                        token,
                        payload,
                    },
                    app_rpc::AppInboundEvent::Notify {
                        from_peer_id,
                        channel,
                        payload,
                    } => AppInboundEventC {
                        kind: AppInboundKindC::Notify,
                        from_peer_id,
                        channel,
                        request_id: 0,
                        token: 0,
                        payload,
                    },
                };
                if sink.add(mapped).is_err() {
                    // Dart cancelled the stream.
                    break;
                }
            }
            Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
            Err(tokio::sync::broadcast::error::RecvError::Lagged(skipped)) => {
                tracing_log_lagged(&instance_id, skipped);
                // Slow consumer; continue draining.
                continue;
            }
        }
    }
    Ok(())
}

/// Reply to an inbound `Call` identified by `token`. Returns `true` if the
/// reply was delivered to the awaiting RPC task, `false` if the token was
/// already replied to / timed out / never existed.
///
/// `status == 0` is convention for "ok"; positive values are application
/// defined; negative values are reserved for transport-level codes (see
/// [`app_rpc_status`]).
pub async fn app_call_reply(
    instance_id: String,
    token: u64,
    status: i32,
    error_msg: String,
    payload: Vec<u8>,
) -> Result<bool, String> {
    let svc = lookup_app_rpc(&instance_id)?;
    Ok(svc.reply_call(token, status, error_msg, payload))
}

/// Local peer id for the given instance, exposed so Dart can label outgoing
/// traffic (the EasyTier route table uses the same `peer_id` space).
pub async fn my_peer_id(instance_id: String) -> Result<u32, String> {
    let svc = lookup_app_rpc_ready(&instance_id, std::time::Duration::from_secs(15)).await?;
    Ok(svc.my_peer_id())
}

fn tracing_log_lagged(instance_id: &str, skipped: u64) {
    // We don't pull `tracing` into AstralNext; just write to stderr at debug
    // verbosity since this is a slow-consumer signal and not a hard error.
    eprintln!(
        "[astral_app_rpc] inbound stream lagged for instance {} (skipped {} events)",
        instance_id, skipped
    );
}
