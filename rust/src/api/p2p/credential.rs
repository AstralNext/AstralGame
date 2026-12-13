//! 进网凭据管理。
//!
//! v2.7 凭据操作已是 `CoreInstance` 的原生方法（内部走本地
//! CredentialManager，并检查调用方持有 network_secret），不再需要旧版
//! `InstanceRpcService` / `CredentialManageRpc` 套壳。

use std::time::Duration;

use easytier::instance::factory::NativeCoreInstance;
use easytier::peers::credential_manager::CredentialCreateOptions;

use super::{parse_instance_id, MANAGER};

/// 房主生成的进网凭据（客人用 `credential_secret` 作为 secure_mode.local_private_key）。
#[derive(Debug, Clone)]
pub struct GeneratedCredentialC {
    pub credential_id: String,
    pub credential_secret: String,
    /// 与 EasyTier CredentialEntry.pubkey 一致（base64），用于踢人时匹配 peer。
    pub pubkey_b64: String,
}

#[derive(Debug, Clone)]
pub struct CredentialInfoC {
    pub credential_id: String,
    pub groups: Vec<String>,
    pub allow_relay: bool,
    pub expiry_unix: i64,
    pub reusable: bool,
}

fn pubkey_b64_from_credential_secret(secret_b64: &str) -> Result<String, String> {
    use base64::Engine;
    let bytes = base64::engine::general_purpose::STANDARD
        .decode(secret_b64.trim())
        .map_err(|e| format!("invalid credential_secret base64: {}", e))?;
    let arr: [u8; 32] = bytes
        .as_slice()
        .try_into()
        .map_err(|_| "credential_secret must be 32 bytes".to_string())?;
    let private = x25519_dalek::StaticSecret::from(arr);
    let public = x25519_dalek::PublicKey::from(&private);
    Ok(base64::engine::general_purpose::STANDARD.encode(public.as_bytes()))
}

async fn lookup_native_instance(
    instance_id: &str,
    timeout: Duration,
) -> Result<std::sync::Arc<NativeCoreInstance>, String> {
    let id = parse_instance_id(instance_id)?;
    let step = Duration::from_millis(50);
    let deadline = std::time::Instant::now() + timeout;
    loop {
        if let Some(instance) = MANAGER.instance(id) {
            return Ok(instance);
        }
        if std::time::Instant::now() >= deadline {
            return Err(format!("instance not ready: {}", instance_id));
        }
        tokio::time::sleep(step).await;
    }
}

/// 管理节点（持有 network_secret）生成进网凭据。
///
/// `ttl_seconds` 必须 > 0。`reusable=false` 时一人一凭（适合短码邀请）。
pub async fn generate_credential(
    instance_id: String,
    ttl_seconds: i64,
    reusable: bool,
) -> Result<GeneratedCredentialC, String> {
    if ttl_seconds <= 0 {
        return Err("ttl_seconds must be positive".to_string());
    }
    let instance = lookup_native_instance(&instance_id, Duration::from_secs(5)).await?;
    let resp = instance
        .generate_credential(CredentialCreateOptions {
            groups: vec![],
            // 客人经公共服务器进房时需要参与中继路由；false 时易出现连上中继马上断开、无 DHCP。
            allow_relay: true,
            allowed_proxy_cidrs: vec![],
            ttl: Duration::from_secs(ttl_seconds as u64),
            credential_id: None,
            reusable,
        })
        .map_err(|e| e.to_string())?;
    let pubkey_b64 = pubkey_b64_from_credential_secret(&resp.secret)?;
    Ok(GeneratedCredentialC {
        credential_id: resp.credential_id,
        credential_secret: resp.secret,
        pubkey_b64,
    })
}

/// 撤销凭据；成功后对端将被踢出（不再受信任）。
pub async fn revoke_credential(instance_id: String, credential_id: String) -> Result<bool, String> {
    let instance = lookup_native_instance(&instance_id, Duration::from_secs(5)).await?;
    instance
        .revoke_credential(&credential_id)
        .map_err(|e| e.to_string())
}

/// 列出当前实例上仍有效的凭据。
pub async fn list_credentials(instance_id: String) -> Result<Vec<CredentialInfoC>, String> {
    let instance = lookup_native_instance(&instance_id, Duration::from_secs(5)).await?;
    Ok(instance
        .credential_snapshots()
        .into_iter()
        .map(|c| CredentialInfoC {
            credential_id: c.credential_id,
            groups: c.groups,
            allow_relay: c.allow_relay,
            expiry_unix: c.expiry_unix,
            reusable: c.reusable.unwrap_or(true),
        })
        .collect())
}
