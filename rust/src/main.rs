#![windows_subsystem = "windows"]
#![allow(non_snake_case)] // COM method name must match the vtable entry
// Port of headset-auto-switch.ps1. Same arguments (-HeadsetOutput etc.), same logic, plus --dry-run.

use std::{fs, io::{Read, Write}, os::windows::{io::IntoRawHandle, process::CommandExt}, path::PathBuf, process::Command, sync::mpsc, time::{Duration, SystemTime}};
use windows::{
    core::{interface, GUID, HRESULT, PCWSTR},
    Win32::{
        Devices::DeviceAndDriverInstallation::*,
        Foundation::{HANDLE, PROPERTYKEY},
        Media::Audio::*,
        System::{Com::{StructuredStorage::PropVariantToStringAlloc, *}, Console::*, SystemInformation::GetLocalTime},
    },
};

// Undocumented; vtable order matters. The first 10 methods are never called.
#[interface("f8679f50-850a-41cf-9c72-430f290290c8")]
unsafe trait IPolicyConfig: windows::core::IUnknown {
    fn m0(&self) -> HRESULT;
    fn m1(&self) -> HRESULT;
    fn m2(&self) -> HRESULT;
    fn m3(&self) -> HRESULT;
    fn m4(&self) -> HRESULT;
    fn m5(&self) -> HRESULT;
    fn m6(&self) -> HRESULT;
    fn m7(&self) -> HRESULT;
    fn m8(&self) -> HRESULT;
    fn m9(&self) -> HRESULT;
    fn SetDefaultEndpoint(&self, id: PCWSTR, role: i32) -> HRESULT;
}
const CLSID_POLICY_CONFIG: GUID = GUID::from_u128(0x870af99c_171d_4f9e_af0d_e63df40c2bc9);
const PKEY_FRIENDLY: PROPERTYKEY = PROPERTYKEY { fmtid: GUID::from_u128(0xa45c254e_df1c_4efd_8020_67d146a850e0), pid: 14 };
const PKEY_ENUMERATOR: PROPERTYKEY = PROPERTYKEY { fmtid: GUID::from_u128(0xa45c254e_df1c_4efd_8020_67d146a850e0), pid: 24 };

type Res<T> = Result<T, Box<dyn std::error::Error>>;

struct Cfg {
    headset_output: String,
    speaker_output: String,
    headset: String,
    headsetcontrol: String,
    interval: u64,
    bluetooth: bool,
    once: bool,
    dry: bool,
    list: bool,
}

// Case-insensitive wildcard match, * and ? only (PowerShell -like also has [..]).
fn like(s: &str, p: &str) -> bool {
    fn m(s: &[char], p: &[char]) -> bool {
        match p.first() {
            None => s.is_empty(),
            Some('*') => (0..=s.len()).any(|i| m(&s[i..], &p[1..])),
            Some('?') => !s.is_empty() && m(&s[1..], &p[1..]),
            Some(c) => s.first() == Some(c) && m(&s[1..], &p[1..]),
        }
    }
    let l = |x: &str| x.to_lowercase().chars().collect::<Vec<_>>();
    m(&l(s), &l(p))
}

fn parse_args() -> Cfg {
    let mut c = Cfg {
        headset_output: "*(SteelSeries Arctis Nova 5)".into(),
        speaker_output: "*(Realtek(R) Audio)".into(),
        headset: "*".into(),
        headsetcontrol: String::new(),
        interval: 1,
        bluetooth: true,
        once: false,
        dry: false,
        list: false,
    };
    let mut a = std::env::args().skip(1);
    while let Some(k) = a.next() {
        // -HeadsetOutput, --headset-output, -headsetoutput all work
        match k.trim_start_matches('-').replace('-', "").to_lowercase().as_str() {
            "once" => c.once = true,
            "dryrun" => {
                c.dry = true;
                c.once = true
            }
            "list" => c.list = true,
            "headsetoutput" => c.headset_output = a.next().unwrap_or_default(),
            "speakeroutput" => c.speaker_output = a.next().unwrap_or_default(),
            "headset" => c.headset = a.next().unwrap_or_default(),
            "headsetcontrol" => c.headsetcontrol = a.next().unwrap_or_default(),
            "interval" => c.interval = a.next().and_then(|v| v.parse().ok()).unwrap_or(1),
            "bluetooth" => c.bluetooth = a.next().is_none_or(|v| v != "0"),
            _ => {}
        }
    }
    c
}

fn exe_dir() -> PathBuf {
    std::env::current_exe().ok().and_then(|p| p.parent().map(|d| d.to_path_buf())).unwrap_or_default()
}

// GUI-subsystem exe has no console; borrow the parent's so --once/--list can print.
fn attach_console() {
    unsafe {
        if let Ok(h) = GetStdHandle(STD_OUTPUT_HANDLE) {
            if !h.is_invalid() && !h.0.is_null() {
                return; // redirected: already usable
            }
        }
        let _ = AttachConsole(ATTACH_PARENT_PROCESS);
        if let Ok(f) = fs::OpenOptions::new().write(true).open("CONOUT$") {
            let _ = SetStdHandle(STD_OUTPUT_HANDLE, HANDLE(f.into_raw_handle()));
        }
    }
}

struct Out {
    path: PathBuf,
    last: String,
    console: bool,
}
impl Out {
    fn log(&mut self, msg: &str) {
        if msg == self.last {
            return; // same message as last time: do not repeat it
        }
        self.last = msg.into();
        if self.console {
            println!("{msg}");
            return;
        }
        if fs::metadata(&self.path).is_ok_and(|m| m.len() > 1 << 20) {
            let _ = fs::rename(&self.path, self.path.with_extension("log.old")); // replaces an old copy on Windows
        }
        let t = unsafe { GetLocalTime() };
        let line = format!("{:04}-{:02}-{:02} {:02}:{:02}:{:02} {msg}\n", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond);
        if let Ok(mut f) = fs::OpenOptions::new().create(true).append(true).open(&self.path) {
            let _ = f.write_all(line.as_bytes());
        }
    }
}

fn prop_str(dev: &IMMDevice, key: &PROPERTYKEY) -> Option<String> {
    unsafe {
        let v = dev.OpenPropertyStore(STGM_READ).ok()?.GetValue(key).ok()?;
        take_pwstr(PropVariantToStringAlloc(&v).ok()?)
    }
}

// Copy a CoTaskMem-allocated string and free it; to_string() alone leaks (this runs every poll).
unsafe fn take_pwstr(p: windows::core::PWSTR) -> Option<String> {
    let s = unsafe { p.to_string() }.ok();
    unsafe { CoTaskMemFree(Some(p.0 as _)) };
    s
}

fn enumerator() -> Res<IMMDeviceEnumerator> {
    Ok(unsafe { CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)? })
}

// (id, friendly name, enumerator name) of active render endpoints
fn outputs() -> Res<Vec<(String, String, String)>> {
    unsafe {
        let col = enumerator()?.EnumAudioEndpoints(eRender, DEVICE_STATE_ACTIVE)?;
        let mut v = vec![];
        for i in 0..col.GetCount()? {
            let d = col.Item(i)?;
            v.push((take_pwstr(d.GetId()?).ok_or("bad endpoint id")?, prop_str(&d, &PKEY_FRIENDLY).unwrap_or_default(), prop_str(&d, &PKEY_ENUMERATOR).unwrap_or_default()));
        }
        Ok(v)
    }
}

fn output_id(name: &str) -> Res<String> {
    // Look the id up by name each time: Windows can give a device a new id after it is re-detected.
    outputs()?
        .into_iter()
        .find(|o| like(&o.1, name))
        .map(|o| o.0)
        .ok_or_else(|| format!("output not found: {name} (run with -List to see names)").into())
}

// Connected Bluetooth stereo output (BTHENUM; BTHHFENUM hands-free is left out), or "". None = enumeration failed.
fn bluetooth_output() -> Option<String> {
    Some(outputs().ok()?.into_iter().find(|o| o.2 == "BTHENUM").map(|o| o.0).unwrap_or_default())
}

fn set_default(id: &str) -> Res<()> {
    unsafe {
        let p: IPolicyConfig = CoCreateInstance(&CLSID_POLICY_CONFIG, None, CLSCTX_ALL)?;
        let w: Vec<u16> = id.encode_utf16().chain([0]).collect();
        for role in 0..3 {
            p.SetDefaultEndpoint(PCWSTR(w.as_ptr()), role).ok()?;
        }
    }
    Ok(())
}

fn default_name() -> String {
    unsafe {
        enumerator()
            .ok()
            .and_then(|e| e.GetDefaultAudioEndpoint(eRender, eConsole).ok())
            .and_then(|d| prop_str(&d, &PKEY_FRIENDLY))
            .unwrap_or_else(|| "?".into())
    }
}

fn find_headsetcontrol(c: &Cfg) -> Option<PathBuf> {
    if !c.headsetcontrol.is_empty() {
        return Some(c.headsetcontrol.clone().into());
    }
    let d = exe_dir();
    let path_dirs: Vec<PathBuf> = std::env::var_os("PATH").map(|p| std::env::split_paths(&p).collect()).unwrap_or_default();
    [d.join("headsetcontrol.exe"), d.join("headsetcontrol-windows-x86_64.exe")]
        .into_iter()
        .chain(path_dirs.into_iter().map(|p| p.join("headsetcontrol.exe")))
        .find(|p| p.is_file())
}

struct HeadsetRead {
    on: bool,
    level: Option<i32>, // None = unknown (-1 or absent)
    charging: bool,
}

fn headset_on(hc: &PathBuf, filter: &str) -> HeadsetRead {
    let Ok(o) = Command::new(hc).args(["-b", "-o", "json"]).creation_flags(0x0800_0000).output() else { return parse_read(b"", filter) };
    parse_read(&o.stdout, filter)
}

fn parse_read(json: &[u8], filter: &str) -> HeadsetRead {
    let off = HeadsetRead { on: false, level: None, charging: false };
    let Ok(j) = serde_json::from_slice::<serde_json::Value>(json) else { return off };
    let s = |d: &serde_json::Value, k: &str| d[k].as_str().unwrap_or("").to_string();
    let Some(d) = j["devices"]
        .as_array()
        .and_then(|a| a.iter().find(|d| d["battery"].is_object() && (like(&s(d, "product"), filter) || like(&s(d, "device"), filter))))
    else {
        return off;
    };
    let charging = d["battery"]["status"].as_str() == Some("BATTERY_CHARGING");
    HeadsetRead {
        on: charging || d["battery"]["status"].as_str() == Some("BATTERY_AVAILABLE"),
        level: d["battery"]["level"].as_i64().filter(|&l| l >= 0).map(|l| l as i32),
        charging,
    }
}

// durum.json: the Pil Gostergesi indicator reads this instead of asking headsetcontrol itself (two askers at once fake "on").
fn status_json(r: &HeadsetRead, time: u64) -> String {
    serde_json::json!({"on": r.on, "battery": r.level, "charging": r.charging, "time": time}).to_string()
}

fn write_status(r: &HeadsetRead) {
    let t = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| d.as_secs());
    let p = exe_dir().join("durum.json");
    let tmp = p.with_extension("json.tmp");
    if fs::write(&tmp, status_json(r, t)).is_ok() {
        let _ = fs::rename(&tmp, &p); // atomic replace: the reader never sees half a file
    }
}

// Arctis Nova 5 / 5X receivers announce power, battery and charging on HID interface 5 by themselves.
// Listening there replaces the every-second query, which made the sound crackle while the headset mic was in use (2026-12-26).
const EVENT_PATHS: [&str; 2] = ["vid_1038&pid_2232&mi_05", "vid_1038&pid_2253&mi_05"];
const HID_GUID: GUID = GUID::from_u128(0x4d1e55b2_f16f_11cf_88cb_001111000030);

const ASK_ROUNDS: u32 = 10;

#[derive(Debug, PartialEq)]
enum Event {
    Opened, // listening started: state is unknown until asked once
    Lost,   // receiver unplugged
    Power(bool),
    Level(i32),
    Charging(bool),
}

fn parse_event(b: &[u8]) -> Option<Event> {
    match *b {
        [0, 0xb9, v, ..] => Some(Event::Power(v == 3)),
        [0, 0xb7, v, ..] => Some(Event::Level(v as i32)),
        [0, 0xbb, v, ..] => Some(Event::Charging(v == 1)),
        _ => None,
    }
}

fn event_path() -> Option<String> {
    unsafe {
        let mut len = 0u32;
        if CM_Get_Device_Interface_List_SizeW(&mut len, &HID_GUID, PCWSTR::null(), CM_GET_DEVICE_INTERFACE_LIST_PRESENT) != CR_SUCCESS {
            return None;
        }
        let mut buf = vec![0u16; len as usize];
        if CM_Get_Device_Interface_ListW(&HID_GUID, PCWSTR::null(), &mut buf, CM_GET_DEVICE_INTERFACE_LIST_PRESENT) != CR_SUCCESS {
            return None; // a device arrived in between: the caller tries again
        }
        buf.split(|&c| c == 0).map(String::from_utf16_lossy).find(|p| {
            let l = p.to_lowercase();
            EVENT_PATHS.iter().any(|e| l.contains(e))
        })
    }
}

// Read-only: never sends anything to the headset.
fn listen(tx: mpsc::Sender<Event>) {
    std::thread::spawn(move || loop {
        if let Some(mut f) = event_path().and_then(|p| fs::File::open(p).ok()) {
            if tx.send(Event::Opened).is_err() {
                return;
            }
            let mut b = [0u8; 65]; // exactly one report: a bigger buffer can return several at once
            while let Ok(n) = f.read(&mut b) {
                if n == 0 {
                    break;
                }
                if let Some(e) = parse_event(&b[..n]) {
                    let _ = tx.send(e);
                }
            }
            let _ = tx.send(Event::Lost);
        }
        std::thread::sleep(Duration::from_secs(2));
    });
}

#[derive(Clone, Copy)]
enum Want {
    Headset,
    Speaker,
    Bluetooth,
}

fn main() {
    let c = parse_args();
    if c.once || c.list {
        attach_console();
    }
    unsafe {
        let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
    }
    let mut out = Out { path: exe_dir().join("headset-auto-switch.log"), last: String::new(), console: c.once || c.list };
    if c.list {
        for o in outputs().unwrap_or_default() {
            println!("{}", o.1);
        }
        return;
    }
    let Some(hc) = find_headsetcontrol(&c) else {
        out.log("ERROR: headsetcontrol.exe not found (put it next to this exe or on PATH)");
        std::process::exit(1);
    };

    let mut on_state: Option<bool> = None; // last accepted headset state; None = first round
    let mut bt = String::new();
    let mut want: Option<Want> = None;
    let mut off_reads = 0;
    let (tx, rx) = mpsc::channel();
    let _keep = tx.clone(); // without a listener recv_timeout must still wait, not fail at once
    // Only when the Nova 5 is the chosen headset: its receiver says nothing about another one.
    if !c.once && c.headset_output.to_lowercase().contains("nova 5") {
        listen(tx);
    }
    let mut listening = false;
    let mut ask = ASK_ROUNDS; // rounds left to ask while the answer is "off"
    let mut read = HeadsetRead { on: false, level: None, charging: false };
    let mut last_round = SystemTime::now();
    let mut next = rx.recv_timeout(Duration::from_millis(if c.once { 0 } else { 500 })).ok();
    loop {
        // A long gap means the PC slept and may have missed an event. Checked before the events: they are newer.
        if last_round.elapsed().map_or(true, |d| d.as_secs() > c.interval + 10) {
            ask = ASK_ROUNDS;
        }
        let mut off_event = false;
        while let Some(e) = next {
            match e {
                Event::Opened => (listening, ask) = (true, ASK_ROUNDS),
                Event::Lost => listening = false,
                Event::Power(v) => {
                    read = HeadsetRead { on: v, level: None, charging: false }; // battery and charging follow in their own events
                    (off_event, ask) = (!v, 0);
                }
                Event::Level(v) => read.level = Some(v),
                Event::Charging(v) => read.charging = v,
            }
            next = rx.try_recv().ok();
        }
        if ask > 0 || !listening {
            read = headset_on(&hc, &c.headset);
            // "off" may be a failed read (HID busy, receiver still waking up): ask a few more times. No sound to disturb while off.
            ask = if read.on { 0 } else { ask.saturating_sub(1) };
        }
        last_round = SystemTime::now();
        if !c.once {
            write_status(&read);
        }
        let on = read.on;
        // Need 2 "off" reads in a row: one failed HeadsetControl read (HID busy) should not flip the output. An "off" event is certain.
        off_reads = if on { 0 } else if off_event { 2 } else { off_reads + 1 };
        let bt_now = if c.bluetooth { bluetooth_output().unwrap_or_else(|| bt.clone()) } else { String::new() };
        let off_target = |b: &str| if b.is_empty() { Want::Speaker } else { Want::Bluetooth };
        match on_state {
            None => {
                want = Some(if on { Want::Headset } else { off_target(&bt_now) });
                on_state = Some(on);
            }
            Some(prev) => {
                if on && !prev {
                    on_state = Some(true);
                    want = Some(Want::Headset);
                } else if !on && prev && off_reads >= 2 {
                    on_state = Some(false);
                    want = Some(off_target(&bt_now));
                }
                if bt_now != bt {
                    // Bluetooth connected (or another one), or disconnected
                    want = Some(if !bt_now.is_empty() {
                        Want::Bluetooth
                    } else if on_state == Some(true) {
                        Want::Headset
                    } else {
                        Want::Speaker
                    });
                }
            }
        }
        bt = bt_now;
        if c.once {
            println!("headset on: {on}\nbluetooth output: {}\ndefault now: {}", if bt.is_empty() { "-" } else { &bt }, default_name());
        }
        if let Some(w) = want {
            let r = (|| -> Res<String> {
                let (id, name) = match w {
                    Want::Headset => (output_id(&c.headset_output)?, c.headset_output.clone()),
                    Want::Speaker => (output_id(&c.speaker_output)?, c.speaker_output.clone()),
                    Want::Bluetooth => (bt.clone(), format!("Bluetooth {bt}")),
                };
                if c.dry {
                    return Ok(format!("would switch to: {name} ({id})"));
                }
                set_default(&id)?;
                Ok(format!("switched to: {name}"))
            })();
            match r {
                Ok(m) => {
                    out.log(&m);
                    want = None;
                }
                Err(e) => out.log(&format!("ERROR: {e}")), // device may be missing right now; retry next round
            }
        }
        if c.once {
            break;
        }
        next = rx.recv_timeout(Duration::from_secs(c.interval)).ok(); // an event wakes it at once
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn receiver_events() {
        // Captured from an Arctis Nova 5 receiver (PID 2232) while switching the headset off and on.
        assert_eq!(parse_event(&[0, 0xb9, 2, 2, 0]), Some(Event::Power(false)));
        assert_eq!(parse_event(&[0, 0xb9, 3, 2, 0]), Some(Event::Power(true)));
        assert_eq!(parse_event(&[0, 0xb7, 0x2e, 2, 0]), Some(Event::Level(46)));
        assert_eq!(parse_event(&[0, 0xbb, 3, 2, 0]), Some(Event::Charging(false)));
        assert_eq!(parse_event(&[0, 0x10, 3]), None);
        assert_eq!(parse_event(&[]), None);
    }

    #[test]
    fn status_file_content() {
        let hc = br#"{"devices":[{"product":"Arctis Nova 5","battery":{"status":"BATTERY_CHARGING","level":51}}]}"#;
        let r = parse_read(hc, "*");
        assert_eq!(status_json(&r, 100), r#"{"battery":51,"charging":true,"on":true,"time":100}"#);
        let r = parse_read(br#"{"devices":[{"product":"x","battery":{"status":"BATTERY_UNAVAILABLE","level":-1}}]}"#, "*");
        assert_eq!(status_json(&r, 7), r#"{"battery":null,"charging":false,"on":false,"time":7}"#);
        assert!(!parse_read(b"garbage", "*").on);
    }
}
