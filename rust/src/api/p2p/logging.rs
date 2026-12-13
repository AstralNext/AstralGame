//! EasyTier 内核日志流与全局事件转发。

use std::sync::Mutex;

use easytier::common::global_ctx::{EventBusSubscriber, GlobalCtxEvent};
use easytier::proto;
use lazy_static::lazy_static;

use crate::frb_generated::StreamSink;

lazy_static! {
    static ref CORE_LOG_SINK: Mutex<Option<StreamSink<CoreLogEventC>>> = Mutex::new(None);
}

/// EasyTier 内核日志事件（替代 UDP 127.0.0.1:9999）。
#[derive(Debug, Clone)]
pub struct CoreLogEventC {
    pub instance_id: String,
    pub message: String,
}

/// Dart 侧订阅内核日志流；后订阅覆盖前订阅。
pub fn subscribe_core_logs(sink: StreamSink<CoreLogEventC>) {
    if let Ok(mut guard) = CORE_LOG_SINK.lock() {
        *guard = Some(sink);
    }
}

pub(super) fn emit_core_log(instance_id: &str, message: &str) {
    // 同时落盘：这是 ET GlobalCtxEvent 的可读摘要（连接、断开、网卡、DHCP 等），
    // 比内核内部日志更直接；来源标记为 ASTRAL_EVENT 以便和 CORE::* 区分。
    tracing::info!(target: "ASTRAL_EVENT", instance = %instance_id, "{}", message);

    let Ok(guard) = CORE_LOG_SINK.lock() else {
        return;
    };
    let Some(sink) = guard.as_ref() else {
        return;
    };
    let _ = sink.add(CoreLogEventC {
        instance_id: instance_id.to_string(),
        message: message.to_string(),
    });
}

fn peer_conn_info_to_string(p: proto::api::instance::PeerConnInfo) -> String {
    format!(
        "my_peer_id: {}, dst_peer_id: {}, tunnel_info: {:?}",
        p.my_peer_id, p.peer_id, p.tunnel
    )
}

fn event_to_message(e: GlobalCtxEvent) -> Option<String> {
    match e {
        GlobalCtxEvent::PeerAdded(p) => Some(format!("peer added. peer_id: {}", p)),
        GlobalCtxEvent::PeerRemoved(p) => Some(format!("peer removed. peer_id: {}", p)),
        GlobalCtxEvent::PeerConnAdded(p) => Some(format!(
            "peer connection added. conn_info: {}",
            peer_conn_info_to_string(p)
        )),
        GlobalCtxEvent::PeerConnRemoved(p) => Some(format!(
            "peer connection removed. conn_info: {}",
            peer_conn_info_to_string(p)
        )),
        GlobalCtxEvent::ListenerAddFailed(p, msg) => Some(format!(
            "listener add failed. listener: {}, msg: {}",
            p, msg
        )),
        GlobalCtxEvent::ListenerAcceptFailed(p, msg) => Some(format!(
            "listener accept failed. listener: {}, msg: {}",
            p, msg
        )),
        GlobalCtxEvent::ListenerAdded(p) => {
            if p.scheme() == "ring" {
                None
            } else {
                Some(format!("listener added. listener: {}", p))
            }
        }
        GlobalCtxEvent::ConnectionAccepted(local, remote) => Some(format!(
            "connection accepted. local: {}, remote: {}",
            local, remote
        )),
        GlobalCtxEvent::ConnectionError(local, remote, err) => Some(format!(
            "connection error. local: {}, remote: {}, err: {}",
            local, remote, err
        )),
        GlobalCtxEvent::TunDeviceReady(dev) => Some(format!("tun device ready. dev: {}", dev)),
        GlobalCtxEvent::TunDeviceError(err) => Some(format!("tun device error. err: {}", err)),
        GlobalCtxEvent::Connecting(dst) => Some(format!("connecting to peer. dst: {}", dst)),
        GlobalCtxEvent::ConnectError(dst, ip_version, err) => Some(format!(
            "connect error. dst: {}, ip_version: {}, err: {}",
            dst, ip_version, err
        )),
        GlobalCtxEvent::VpnPortalStarted(portal) => {
            Some(format!("vpn portal started. portal: {}", portal))
        }
        GlobalCtxEvent::VpnPortalClientConnected(portal, client_addr) => Some(format!(
            "vpn portal client connected. portal: {}, client_addr: {}",
            portal, client_addr
        )),
        GlobalCtxEvent::VpnPortalClientDisconnected(portal, client_addr) => Some(format!(
            "vpn portal client disconnected. portal: {}, client_addr: {}",
            portal, client_addr
        )),
        GlobalCtxEvent::DhcpIpv4Changed(old, new) => {
            Some(format!("dhcp ip changed. old: {:?}, new: {:?}", old, new))
        }
        GlobalCtxEvent::DhcpIpv4Conflicted(ip) => Some(format!("dhcp ip conflict. ip: {:?}", ip)),
        GlobalCtxEvent::DhcpIpv6Changed(old, new) => {
            Some(format!("dhcp ipv6 changed. old: {:?}, new: {:?}", old, new))
        }
        GlobalCtxEvent::DhcpIpv6Conflicted(ip) => Some(format!("dhcp ipv6 conflict. ip: {:?}", ip)),
        GlobalCtxEvent::PortForwardAdded(cfg) => {
            Some(format!("port forward added. cfg: {:?}", cfg))
        }
        GlobalCtxEvent::ListenerPortMappingEstablished {
            local_listener,
            mapped_listener,
            backend,
        } => Some(format!(
            "listener port mapping established. local: {}, mapped: {}, backend: {}",
            local_listener, mapped_listener, backend
        )),
        GlobalCtxEvent::PublicIpv6Changed(old, new) => Some(format!(
            "public ipv6 changed. old: {:?}, new: {:?}",
            old, new
        )),
        GlobalCtxEvent::PublicIpv6RoutesUpdated(added, removed) => Some(format!(
            "public ipv6 routes updated. added: {:?}, removed: {:?}",
            added, removed
        )),
        GlobalCtxEvent::UdpBroadcastRelayStartResult {
            capture_backend,
            error,
        } => Some(format!(
            "udp broadcast relay start result. backend: {:?}, error: {:?}",
            capture_backend, error
        )),
        GlobalCtxEvent::CredentialChanged => Some("credential changed".to_string()),
        GlobalCtxEvent::ConfigPatched(_) => None,
        GlobalCtxEvent::ProxyCidrsUpdated(_, _) => None,
    }
}

/// Forward EasyTier events to Dart via [subscribe_core_logs].
pub(super) fn spawn_instance_event_forwarder(
    events: EventBusSubscriber,
    instance_id: String,
) -> tokio::task::JoinHandle<()> {
    spawn_event_forwarder(events, instance_id)
}

fn spawn_event_forwarder(
    mut events: EventBusSubscriber,
    instance_id: String,
) -> tokio::task::JoinHandle<()> {
    tokio::spawn(async move {
        loop {
            match events.recv().await {
                Ok(e) => {
                    if let Some(msg) = event_to_message(e) {
                        emit_core_log(&instance_id, &msg);
                    }
                }
                Err(err) => {
                    eprintln!("event receive error: {:?}", err);
                    match err {
                        tokio::sync::broadcast::error::RecvError::Closed => {
                            emit_core_log(
                                &instance_id,
                                "event channel closed; stop handling events",
                            );
                            break;
                        }
                        tokio::sync::broadcast::error::RecvError::Lagged(n) => {
                            let msg = format!("event lagged, dropped {} events", n);
                            eprintln!("{}", msg);
                            emit_core_log(&instance_id, &msg);
                        }
                    }
                }
            }
        }
    })
}
