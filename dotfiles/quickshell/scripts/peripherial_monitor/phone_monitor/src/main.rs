use futures_util::StreamExt;
use serde::{Deserialize, Serialize};
use std::fs::{self, File};
use std::io::Write;
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::Duration;
use zbus::fdo::DBusProxy;
use zbus::message::Type as MessageType;
use zbus::zvariant::OwnedValue;
use zbus::{Connection, MatchRule, MessageStream};

const STATE_PATH: &str = "/tmp/phone_state.json";
const KDECONNECT_DEST: &str = "org.kde.kdeconnect";
const KDECONNECT_DAEMON_PATH: &str = "/modules/kdeconnect";
const KDECONNECT_DAEMON_IFACE: &str = "org.kde.kdeconnect.daemon";

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BatteryState {
    pub level: i32,
    pub charging: bool,
    pub available: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CellularState {
    pub signal: i32,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PhoneState {
    pub connected: bool,
    #[serde(rename = "deviceId")]
    pub device_id: String,
    pub name: String,
    pub ip: String,
    pub battery: BatteryState,
    pub cellular: CellularState,
}

impl Default for PhoneState {
    fn default() -> Self {
        Self {
            connected: false,
            device_id: String::new(),
            name: "No Phone Connected".to_string(),
            ip: String::new(),
            battery: BatteryState {
                level: -1,
                charging: false,
                available: false,
            },
            cellular: CellularState { signal: -1 },
        }
    }
}

fn write_atomic(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    let tmp = path.with_file_name(format!(
        "{}.tmp.{}",
        path.file_name().and_then(|n| n.to_str()).unwrap_or("state"),
        std::process::id()
    ));
    let res = (|| {
        let mut f = File::create(&tmp)?;
        f.write_all(bytes)?;
        if !bytes.ends_with(b"\n") {
            f.write_all(b"\n")?;
        }
        f.flush()?;
        drop(f);
        fs::rename(&tmp, path)
    })();
    if res.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    res
}

fn write_state_atomic(state: &PhoneState) -> Option<String> {
    let json = serde_json::to_string_pretty(state).ok()?;
    let _ = write_atomic(Path::new(STATE_PATH), json.as_bytes());
    Some(json)
}

async fn get_active_device_id(conn: &Connection) -> Option<String> {
    for only_reachable in [true, false] {
        if let Ok(reply) = conn
            .call_method(
                Some(KDECONNECT_DEST),
                KDECONNECT_DAEMON_PATH,
                Some(KDECONNECT_DAEMON_IFACE),
                "devices",
                &(only_reachable, true),
            )
            .await
        {
            if let Ok(devs) = reply.body().deserialize::<Vec<String>>() {
                if let Some(dev) = devs.into_iter().find(|d| !d.is_empty()) {
                    return Some(dev);
                }
            }
        }
    }
    None
}

async fn get_prop<T>(conn: &Connection, path: &str, iface: &str, prop: &str) -> Option<T>
where
    T: TryFrom<OwnedValue>,
{
    let reply = conn
        .call_method(
            Some(KDECONNECT_DEST),
            path,
            Some("org.freedesktop.DBus.Properties"),
            "Get",
            &(iface, prop),
        )
        .await
        .ok()?;
    let val: OwnedValue = reply.body().deserialize().ok()?;
    T::try_from(val).ok()
}

fn extract_ipv4(raw: &str) -> String {
    for word in raw.split(|c: char| !c.is_alphanumeric() && c != '.') {
        let parts: Vec<&str> = word.split('.').collect();
        if parts.len() == 4 && parts.iter().all(|p| p.parse::<u8>().is_ok()) {
            return word.to_string();
        }
    }
    String::new()
}

async fn query_phone_state(conn: &Connection) -> PhoneState {
    let Some(dev) = get_active_device_id(conn).await else {
        return PhoneState::default();
    };

    let dev_path = format!("/modules/kdeconnect/devices/{dev}");
    let bat_path = format!("{dev_path}/battery");
    let conn_path = format!("{dev_path}/connectivity_report");
    let dev_iface = "org.kde.kdeconnect.device";

    let (name_opt, connected_opt, addrs_opt, level_opt, charging_opt, signal_opt) = tokio::join!(
        get_prop::<String>(conn, &dev_path, dev_iface, "name"),
        get_prop::<bool>(conn, &dev_path, dev_iface, "isReachable"),
        get_prop::<Vec<String>>(conn, &dev_path, dev_iface, "reachableAddresses"),
        get_prop::<i32>(
            conn,
            &bat_path,
            "org.kde.kdeconnect.device.battery",
            "charge"
        ),
        get_prop::<bool>(
            conn,
            &bat_path,
            "org.kde.kdeconnect.device.battery",
            "isCharging"
        ),
        get_prop::<i32>(
            conn,
            &conn_path,
            "org.kde.kdeconnect.device.connectivity_report",
            "cellularNetworkStrength"
        ),
    );

    let name = name_opt.filter(|s| !s.is_empty()).unwrap_or_else(|| "Phone".to_string());
    let ip = addrs_opt
        .unwrap_or_default()
        .into_iter()
        .find_map(|addr| {
            let v4 = extract_ipv4(&addr);
            if v4.is_empty() { None } else { Some(v4) }
        })
        .unwrap_or_default();
    let level = level_opt.unwrap_or(-1);

    PhoneState {
        connected: connected_opt.unwrap_or(false),
        device_id: dev,
        name,
        ip,
        battery: BatteryState {
            level,
            charging: charging_opt.unwrap_or(false),
            available: level >= 0,
        },
        cellular: CellularState {
            signal: signal_opt.unwrap_or(-1),
        },
    }
}

async fn ring_phone(conn: &Connection, dev: &str) {
    let path = format!("/modules/kdeconnect/devices/{dev}/findmyphone");
    let _ = conn
        .call_method(
            Some(KDECONNECT_DEST),
            path.as_str(),
            Some("org.kde.kdeconnect.device.findmyphone"),
            "ring",
            &(),
        )
        .await;
}

async fn browse_phone(conn: &Connection, dev: &str) {
    let path = format!("/modules/kdeconnect/devices/{dev}/sftp");
    let ok = conn
        .call_method(
            Some(KDECONNECT_DEST),
            path.as_str(),
            Some("org.kde.kdeconnect.device.sftp"),
            "startBrowsing",
            &(),
        )
        .await
        .is_ok();

    if !ok {
        let _ = Command::new("kdeconnect-cli")
            .args(["-d", dev, "--mount"])
            .status();
        let uid = Command::new("id")
            .arg("-u")
            .output()
            .ok()
            .filter(|o| o.status.success())
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| "1000".to_string());
        let mnt = format!("/run/user/{uid}/{dev}");
        let _ = Command::new("xdg-open").arg(mnt).spawn();
    }
}

async fn ping_phone(conn: &Connection, dev: &str) {
    let path = format!("/modules/kdeconnect/devices/{dev}/ping");
    let ok = conn
        .call_method(
            Some(KDECONNECT_DEST),
            path.as_str(),
            Some("org.kde.kdeconnect.device.ping"),
            "sendPing",
            &(),
        )
        .await
        .is_ok();

    if !ok {
        let _ = Command::new("kdeconnect-cli")
            .args(["-d", dev, "--ping"])
            .status();
    }
}

fn open_app() {
    let _ = Command::new("kdeconnect-app")
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
}

async fn run_daemon(conn: &Connection) -> zbus::Result<()> {
    let proxy = DBusProxy::new(conn).await?;

    let kde_signals = MatchRule::builder()
        .msg_type(MessageType::Signal)
        .path_namespace(KDECONNECT_DAEMON_PATH)?
        .build();
    proxy.add_match_rule(kde_signals).await?;

    let owner_rule = MatchRule::builder()
        .msg_type(MessageType::Signal)
        .interface("org.freedesktop.DBus")?
        .member("NameOwnerChanged")?
        .arg(0, KDECONNECT_DEST)?
        .build();
    proxy.add_match_rule(owner_rule).await?;

    let mut stream = MessageStream::from(conn);

    let initial = query_phone_state(conn).await;
    write_state_atomic(&initial);
    let mut last_state = Some(initial);

    let debounce = tokio::time::sleep(Duration::from_secs(86400));
    tokio::pin!(debounce);
    let mut pending_refresh = false;

    loop {
        tokio::select! {
            _ = tokio::signal::ctrl_c() => {
                break;
            }
            maybe_msg = stream.next() => {
                let Some(Ok(msg)) = maybe_msg else {
                    if maybe_msg.is_none() {
                        break;
                    }
                    continue;
                };
                if msg.message_type() != MessageType::Signal {
                    continue;
                }
                let header = msg.header();
                let is_kde_path = header
                    .path()
                    .map(|p| p.as_str().starts_with(KDECONNECT_DAEMON_PATH))
                    .unwrap_or(false);
                let is_owner_change = header
                    .interface()
                    .map(|i| i.as_str() == "org.freedesktop.DBus")
                    .unwrap_or(false)
                    && header
                        .member()
                        .map(|m| m.as_str() == "NameOwnerChanged")
                        .unwrap_or(false)
                    && msg
                        .body()
                        .deserialize::<(String, String, String)>()
                        .map(|(name, _, _)| name == KDECONNECT_DEST)
                        .unwrap_or(false);

                if is_kde_path || is_owner_change {
                    pending_refresh = true;
                    debounce.as_mut().reset(tokio::time::Instant::now() + Duration::from_millis(120));
                }
            }
            _ = &mut debounce, if pending_refresh => {
                pending_refresh = false;
                let state = query_phone_state(conn).await;
                if last_state.as_ref() != Some(&state) {
                    write_state_atomic(&state);
                    last_state = Some(state);
                }
            }
        }
    }

    Ok(())
}

#[tokio::main(flavor = "current_thread")]
async fn main() {
    let args: Vec<String> = std::env::args().collect();
    let action = args.get(1).map(|s| s.as_str()).unwrap_or("daemon");

    if action == "app" {
        open_app();
        return;
    }

    let Ok(conn) = Connection::session().await else {
        if action == "poll" {
            let state = PhoneState::default();
            if let Some(json) = write_state_atomic(&state) {
                println!("{json}");
            }
        }
        return;
    };

    match action {
        "daemon" => {
            let _ = run_daemon(&conn).await;
        }
        "ring" => {
            if let Some(dev) = get_active_device_id(&conn).await {
                ring_phone(&conn, &dev).await;
            }
        }
        "browse" | "mount" => {
            if let Some(dev) = get_active_device_id(&conn).await {
                browse_phone(&conn, &dev).await;
            }
        }
        "ping" => {
            if let Some(dev) = get_active_device_id(&conn).await {
                ping_phone(&conn, &dev).await;
            }
        }
        "poll" | _ => {
            let state = query_phone_state(&conn).await;
            if let Some(json) = write_state_atomic(&state) {
                println!("{json}");
            }
        }
    }
}
