//! 实例生命周期与 LAN NAT。

use easytier::common::config::{
    normalize_secure_mode_config, ConfigFileControl, ConfigLoader, TomlConfigLoader,
};
use easytier::proto::api::manage::NetworkInstanceRunningInfo;

use super::logging::emit_core_log;
use super::tun::forget_tun_fd;
use super::{parse_instance_id, MANAGER, RT};

#[cfg(target_os = "windows")]
use super::nic::spawn_set_nic_metric_task;

pub(super) async fn get_instance_info(
    instance_id: &str,
) -> Result<NetworkInstanceRunningInfo, String> {
    let id = parse_instance_id(instance_id)?;
    MANAGER
        .network_info(id)
        .await
        .ok_or_else(|| "instance not found".to_string())
}

pub async fn is_easytier_running(instance_id: String) -> bool {
    let Ok(id) = parse_instance_id(&instance_id) else {
        return false;
    };
    MANAGER
        .instance(id)
        .is_some_and(|instance| instance.is_ready())
}

/// 局域网地址映射：在玩家物理网段里挑一个假地址（默认 .250）。
pub fn lan_nat_pick_fake_ip() -> Result<String, String> {
    crate::lan_nat::pick_fake_ip().map(|ip| ip.to_string())
}

/// 给实例挂上 LAN NAT：房主虚拟 IP ↔ fake_ip（端口用于学习房主并限制改写范围）。
pub async fn set_lan_nat(
    instance_id: String,
    fake_ip: String,
    ports: Vec<u16>,
) -> Result<(), String> {
    let id = parse_instance_id(&instance_id)?;
    let fake: std::net::Ipv4Addr = fake_ip
        .trim()
        .parse()
        .map_err(|e| format!("invalid fake ip {fake_ip}: {e}"))?;
    if ports.is_empty() {
        return Err("lan_nat ports is empty".to_string());
    }
    let instance = MANAGER
        .instance(id)
        .ok_or_else(|| "instance not found".to_string())?;
    let (state, first) = crate::lan_nat::register(&instance_id, fake, ports);
    if first {
        let peer_manager = instance.peer_manager();
        peer_manager
            .add_nic_packet_process_pipeline(Box::new(crate::lan_nat::NicNatFilter::new(
                state.clone(),
            )))
            .await;
        peer_manager
            .add_packet_process_pipeline(Box::new(crate::lan_nat::PeerNatFilter::new(state)))
            .await;
    }
    Ok(())
}

/// 撤掉 LAN NAT。
pub async fn clear_lan_nat(instance_id: String) -> Result<(), String> {
    crate::lan_nat::unregister(&instance_id);
    Ok(())
}

pub async fn create_instance(config_toml: String, watch_event: bool) -> Result<String, String> {
    // Keep work on the shared RT (same as the old JoinHandle path), then await
    // here so Dart gets a plain String without FRB opaque handles.
    RT.spawn(async move {
        let cfg = TomlConfigLoader::new_from_str(&config_toml)
            .map_err(|e| format!("invalid config toml: {}", e))?;
        let instance_id = cfg.get_id();
        let instance_id_str = instance_id.to_string();

        // EasyTier 加载 TOML 时不会自动补全 secure_mode 密钥；enabled 但未写
        // local_private_key 时连公共节点会报 "local private key is not set"。
        if let Some(sm) = cfg.get_secure_mode() {
            if sm.enabled {
                let had_priv = sm.local_private_key.is_some();
                let processed = normalize_secure_mode_config(sm)
                    .map_err(|e| format!("invalid secure_mode: {}", e))?;
                cfg.set_secure_mode(Some(processed));
                if !had_priv {
                    emit_core_log(
                        &instance_id_str,
                        "secure_mode: generated local keypair (missing in toml)",
                    );
                }
            }
        }

        let network_identity = cfg.get_network_identity();
        let hostname = cfg.get_hostname();
        let dhcp = cfg.get_dhcp();
        let ipv4 = cfg.get_ipv4().map(|ip| ip.to_string()).unwrap_or_else(|| "none".to_string());
        let listeners = cfg.get_listeners()
            .map(|l| l.iter().map(|u| u.to_string()).collect::<Vec<_>>().join(", "))
            .unwrap_or_else(|| "none".to_string());
        let peers = cfg
            .get_peers()
            .iter()
            .map(|p| p.uri.to_string())
            .collect::<Vec<_>>()
            .join(", ");
        let secure_enabled = cfg
            .get_secure_mode()
            .map(|sm| sm.enabled)
            .unwrap_or(false);
        let secure_has_key = cfg
            .get_secure_mode()
            .and_then(|sm| sm.local_private_key)
            .is_some();

        let config_msg = format!(
            "instance starting. instance_id: {}, network_name: {}, hostname: {}, dhcp: {}, ipv4: {}, secure_mode: enabled={}, has_local_key={}, listeners: [{}], peers: [{}]",
            instance_id,
            network_identity.network_name,
            hostname,
            dhcp,
            ipv4,
            secure_enabled,
            secure_has_key,
            listeners,
            peers
        );
        emit_core_log(&instance_id_str, &config_msg);

        let dev_name = cfg.get_flags().dev_name;
        MANAGER
            .run_network_instance(cfg, ConfigFileControl::STATIC_CONFIG)
            .map_err(|e| format!("start instance failed: {}", e))?;

        // 等虚拟网卡出现后把接口跃点压到 1（wintun 自动跃点为 5）；失败不影响启动。
        #[cfg(target_os = "windows")]
        spawn_set_nic_metric_task(&instance_id_str, &dev_name);
        #[cfg(not(target_os = "windows"))]
        let _ = dev_name;

        // 事件订阅尽早挂上，启动失败（如 Wintun / 静态 ipv4）仍能进 GUI。
        // 不在此强制等 astral_app_rpc：客户端启动路径不依赖它；需要 RPC 的调用方自行重试。
        if watch_event {
            if let Some(instance) = MANAGER.instance(instance_id) {
                if let Some(subscriber) =
                    easytier::instance::factory::subscribe_native_instance_event(&instance)
                {
                    super::logging::spawn_instance_event_forwarder(
                        subscriber,
                        instance_id_str.clone(),
                    );
                }
            }
        }

        Ok(instance_id_str)
    })
    .await
    .map_err(|e| format!("join handle error: {}", e))?
}

pub async fn close_instance(instance_id: String) -> Result<(), String> {
    crate::lan_nat::unregister(&instance_id);
    let fd_owner = instance_id.clone();
    // delete_network_instances 需要在 tokio runtime 上下文中执行；统一搬到共享 RT。
    let result = RT
        .spawn(async move {
            let id = parse_instance_id(&instance_id)?;
            MANAGER
                .delete_network_instances(vec![id])
                .await
                .map_err(|e| format!("delete instance failed: {}", e))?;
            Ok::<(), String>(())
        })
        .await
        .map_err(|e| format!("join handle error: {}", e))?;
    // 实例真正停止后再关闭 TUN fd，避免提前截断仍在运行的实例。
    if result.is_ok() {
        forget_tun_fd(&fd_owner);
    }
    result
}
