//! EasyTier P2P 网桥的 API 门面。
//!
//! 原单文件实现按职责拆分为子模块：
//! - [`tun`]：移动端 TUN fd 所有权管理
//! - [`nic`]：Windows wintun 网卡跃点设置
//! - [`logging`]：内核日志与全局事件转发
//! - [`instance`]：实例创建/关闭与 LAN NAT
//! - [`status`]：网络状态快照
//! - [`rpc`]：应用层 peer RPC
//! - [`credential`]：进网凭据管理
//!
//! 对外仍以 `crate::api::p2p::*` 使用，子模块的公开项统一在此重导出。

pub mod credential;
pub mod instance;
pub mod logging;
mod nic;
pub mod rpc;
pub mod status;
pub mod tun;

pub use credential::{
    generate_credential, list_credentials, revoke_credential, CredentialInfoC, GeneratedCredentialC,
};
pub use instance::{
    clear_lan_nat, close_instance, create_instance, is_easytier_running, lan_nat_pick_fake_ip,
    set_lan_nat,
};
pub use logging::{subscribe_core_logs, CoreLogEventC};
pub use rpc::{
    app_call, app_call_reply, app_notify, app_rpc_status, my_peer_id, peer_ping,
    subscribe_app_inbound, AppCallResultC, AppInboundEventC, AppInboundKindC,
};
pub use status::{
    get_network_status, network_status_from_info, peer_route_pairs_from_info, KVNetworkStatus,
    KVNodeConnectionStats, KVNodeInfo, NodeHopStats,
};
pub use tun::set_tun_fd;

pub use easytier::common::global_ctx::{EventBusSubscriber, GlobalCtxEvent};
pub use easytier::proto;
pub use easytier::proto::api::instance::{PeerRoutePair, Route};
pub use easytier::proto::common::NatType;

use easytier::instance::factory::{native_cli_instance_manager, NativeInstanceManager};
use lazy_static::lazy_static;
use tokio::runtime::Runtime;
use uuid::Uuid;

pub(crate) const LOCAL_SYNTHETIC_PEER_ID: u32 = 0;

lazy_static! {
    pub(crate) static ref RT: Runtime = Runtime::new().expect("failed to create tokio runtime");
    // 上游把签名改成了 (shared_runtime, thread_count) -> Result；这里固定不开共享
    // runtime（每个实例自建），与既有行为一致。切换 shared_runtime 需单独验证。
    pub(crate) static ref MANAGER: NativeInstanceManager =
        native_cli_instance_manager(false, 0).expect("failed to create easytier instance manager");
}

pub(crate) fn parse_instance_id(instance_id: &str) -> Result<Uuid, String> {
    Uuid::parse_str(instance_id).map_err(|e| format!("invalid instance_id: {}", e))
}

/// Eagerly initialize the shared Tokio runtime used by EasyTier bindings.
pub(crate) fn ensure_runtime() {
    lazy_static::initialize(&RT);
}
