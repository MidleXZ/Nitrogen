//! Shows the playing song in Discord through its local pipe. Off unless the listener enters an application ID.
use super::{library::Song, plays::unix, Events, Value};
use serde_json::json;
use std::{
    io::{self, Read, Write},
    sync::mpsc,
    thread,
    time::Duration,
};

trait Pipe: Read + Write {}
impl<T: Read + Write> Pipe for T {}

fn connect() -> io::Result<Box<dyn Pipe>> {
    let mut last = io::Error::from(io::ErrorKind::NotFound);
    for n in 0..10 {
        #[cfg(windows)]
        let found = std::fs::OpenOptions::new()
            .read(true)
            .write(true)
            .open(format!(r"\\.\pipe\discord-ipc-{n}"));
        #[cfg(unix)]
        let found = {
            let folder = ["XDG_RUNTIME_DIR", "TMPDIR"]
                .iter()
                .find_map(|k| std::env::var(k).ok())
                .unwrap_or_else(|| "/tmp".into());
            std::os::unix::net::UnixStream::connect(format!("{folder}/discord-ipc-{n}"))
        };
        match found {
            Ok(pipe) => return Ok(Box::new(pipe)),
            Err(e) => last = e,
        }
    }
    Err(last)
}
fn send(pipe: &mut dyn Pipe, op: u32, body: &Value) -> io::Result<Value> {
    let body = body.to_string();
    let mut frame = op.to_le_bytes().to_vec();
    frame.extend((body.len() as u32).to_le_bytes());
    frame.extend(body.as_bytes());
    pipe.write_all(&frame)?;
    let mut head = [0; 8];
    pipe.read_exact(&mut head)?;
    let length = u32::from_le_bytes(head[4..].try_into().unwrap()) as usize;
    if length > 1 << 20 {
        return Err(io::Error::other("unexpected answer"));
    }
    let mut answer = vec![0; length];
    pipe.read_exact(&mut answer)?;
    let answer: Value = serde_json::from_slice(&answer)?;
    // Discord closes with a code and a message, such as an unknown application ID.
    if head[0] == 2 || answer["evt"] == "ERROR" {
        let why = answer["message"]
            .as_str()
            .or(answer["data"]["message"].as_str());
        return Err(io::Error::other(
            why.unwrap_or("Discord refused").to_owned(),
        ));
    }
    Ok(answer)
}
pub fn activity(song: &Song, position: f64, speed: f64) -> Value {
    // Discord accepts 2 to 128 characters per line.
    let line = |s: &str| {
        let s = s.chars().take(127).collect::<String>();
        if s.chars().count() < 2 {
            format!("{s} ")
        } else {
            s
        }
    };
    let start = unix().saturating_sub((position / speed) as u64);
    let mut out = json!({
        "type": 2, "details": line(&song.title), "state": line(&song.artist),
        "timestamps": {"start": start},
    });
    if let Some(ms) = song.duration {
        out["timestamps"]["end"] = json!(start + (ms as f64 / 1000.0 / speed) as u64);
    }
    if song.cover.starts_with("https://") && song.cover.len() <= 256 {
        out["assets"] = json!({"large_image": song.cover});
        if !song.album.is_empty() {
            out["assets"]["large_text"] = json!(line(&song.album));
        }
    }
    out
}
pub struct Discord {
    show: mpsc::Sender<Option<Value>>,
    shown: (String, f64),
}
impl Discord {
    pub fn new(id: String, events: Events) -> Self {
        let (show, rx) = mpsc::channel::<Option<Value>>();
        thread::spawn(move || {
            let say = |text: &str| drop(events.send(("discord".into(), json!(text))));
            let mut pipe = None::<Box<dyn Pipe>>;
            let mut wanted = None;
            loop {
                // Without Discord running, look for it again every 15 seconds.
                let wait = Duration::from_secs(if pipe.is_some() { 3600 } else { 15 });
                match rx.recv_timeout(wait) {
                    Ok(next) => wanted = rx.try_iter().last().unwrap_or(next),
                    Err(mpsc::RecvTimeoutError::Timeout) => {}
                    Err(_) => return,
                }
                if pipe.is_none() {
                    let hello = json!({"v": 1, "client_id": id});
                    match connect().and_then(|mut p| send(&mut *p, 0, &hello).map(|_| p)) {
                        Ok(p) => {
                            pipe = Some(p);
                            say("Connected")
                        }
                        Err(e) if e.kind() == io::ErrorKind::Other => {
                            return say(&format!("Discord answered: {e}"))
                        }
                        Err(_) => {
                            say("Waiting for Discord");
                            continue;
                        }
                    }
                }
                let body = json!({"cmd": "SET_ACTIVITY", "nonce": unix().to_string(),
                    "args": {"pid": std::process::id(), "activity": wanted}});
                if send(&mut **pipe.as_mut().unwrap(), 1, &body).is_err() {
                    pipe = None;
                    say("Waiting for Discord")
                }
                // Discord allows five updates in twenty seconds.
                thread::sleep(Duration::from_secs(4));
            }
        });
        Self {
            show,
            shown: (String::from("-"), 0.0),
        }
    }
    pub fn follow(&mut self, song: Option<&Song>, playing: bool, position: f64, speed: f64) {
        let song = song.filter(|_| playing);
        let id = song.map(|s| s.id.as_str()).unwrap_or_default();
        // The start time only moves after a seek or a pause.
        let start = unix() as f64 - position / speed;
        if self.shown.0 == id && (id.is_empty() || (start - self.shown.1).abs() < 3.0) {
            return;
        }
        self.shown = (id.to_owned(), start);
        let _ = self.show.send(song.map(|s| activity(s, position, speed)));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn activity_fits_the_limits_of_discord() {
        let song = Song {
            title: "é".repeat(300),
            artist: "X".into(),
            cover: "https://example.com/a.jpg".into(),
            duration: Some(60_000),
            ..Default::default()
        };
        let a = activity(&song, 10.0, 1.0);
        assert_eq!(a["details"].as_str().unwrap().chars().count(), 127);
        assert_eq!(a["state"], "X ");
        let t = &a["timestamps"];
        assert_eq!(
            t["end"].as_u64().unwrap() - t["start"].as_u64().unwrap(),
            60
        );
    }
    struct Loop(io::Cursor<Vec<u8>>, Vec<u8>);
    impl Read for Loop {
        fn read(&mut self, b: &mut [u8]) -> io::Result<usize> {
            self.0.read(b)
        }
    }
    impl Write for Loop {
        fn write(&mut self, b: &[u8]) -> io::Result<usize> {
            self.1.write(b)
        }
        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }
    #[test]
    fn frames_and_refusals() {
        let reply = |op: u8, body: &str| {
            let mut v = vec![op, 0, 0, 0];
            v.extend((body.len() as u32).to_le_bytes());
            v.extend(body.as_bytes());
            Loop(io::Cursor::new(v), vec![])
        };
        let mut ok = reply(1, "{\"evt\":null}");
        send(&mut ok, 1, &json!({"a": 1})).unwrap();
        assert_eq!(ok.1, b"\x01\0\0\0\x07\0\0\0{\"a\":1}");
        let mut no = reply(2, "{\"code\":4000,\"message\":\"Invalid Client ID\"}");
        let e = send(&mut no, 0, &json!({})).unwrap_err();
        assert_eq!(e.to_string(), "Invalid Client ID");
    }
}
