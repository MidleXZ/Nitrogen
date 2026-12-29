//! A small page for phones on the same network. It runs only while the listener keeps it on, and only
//! someone with the address from the QR code can use it. The address holds a new secret every time.
use super::{json, wifi, Value};
use std::{
    fs,
    io::{self, Read, Write},
    net::{Ipv4Addr, TcpListener, TcpStream, UdpSocket},
    sync::{
        atomic::{AtomicBool, AtomicUsize, Ordering::Relaxed},
        mpsc, Arc, Mutex,
    },
    thread::{self, sleep},
    time::Duration,
};

const PAGE: &str = include_str!("remote.html");
const MOST_PHONES: usize = 24;

struct Shared {
    secret: String,
    state: Mutex<Value>,
    stop: AtomicBool,
    busy: AtomicUsize,
    presses: Mutex<mpsc::Sender<(String, Value)>>,
}
pub struct Remote {
    shared: Arc<Shared>,
    pub presses: mpsc::Receiver<(String, Value)>,
    pub url: String,
}
impl Drop for Remote {
    fn drop(&mut self) {
        self.shared.stop.store(true, Relaxed)
    }
}
impl Remote {
    pub fn open(net: &wifi::Net) -> Result<Self, String> {
        let host = address(net).ok_or("Connect this computer to a network first.")?;
        // The usual port may still belong to another copy.
        let door = TcpListener::bind((net.listen(), net.port + 1))
            .or_else(|_| TcpListener::bind((net.listen(), 0)))
            .and_then(|door| door.set_nonblocking(true).map(|_| door))
            .map_err(|e| format!("Could not start the phone remote. {e}"))?;
        let port = door.local_addr().map_err(|e| e.to_string())?.port();
        let secret = wifi::random::<16>().map(|b| format!("{b:02x}")).concat();
        let url = format!("http://{host}:{port}/{secret}/");
        let (send, presses) = mpsc::channel();
        let shared = Arc::new(Shared {
            secret,
            state: Mutex::new(json!({})),
            stop: AtomicBool::new(false),
            busy: AtomicUsize::new(0),
            presses: Mutex::new(send),
        });
        let own = shared.clone();
        thread::spawn(move || {
            while !own.stop.load(Relaxed) {
                let Ok((phone, _)) = door.accept() else {
                    sleep(Duration::from_millis(30));
                    continue;
                };
                if own.busy.fetch_add(1, Relaxed) >= MOST_PHONES {
                    own.busy.fetch_sub(1, Relaxed);
                    continue;
                }
                let own = own.clone();
                thread::spawn(move || {
                    let _ = answer(phone, &own);
                    own.busy.fetch_sub(1, Relaxed);
                });
            }
        });
        Ok(Self {
            shared,
            presses,
            url,
        })
    }
    pub fn show(&self, state: Value) {
        *self.shared.state.lock().unwrap_or_else(|e| e.into_inner()) = state
    }
    /// The address as rows of ones and zeros for the interface to draw.
    pub fn code(&self) -> Vec<String> {
        let code = qrcodegen::QrCode::encode_text(&self.url, qrcodegen::QrCodeEcc::Medium)
            .expect("the address is short");
        let row = |y| {
            (0..code.size())
                .map(|x| if code.get_module(x, y) { '1' } else { '0' })
                .collect()
        };
        (0..code.size()).map(row).collect()
    }
}
/// The address of this computer that a phone can reach.
fn address(net: &wifi::Net) -> Option<Ipv4Addr> {
    // Asks the system which way leads outside. Nothing is sent.
    let way = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0))
        .ok()
        .and_then(|s| {
            s.connect((Ipv4Addr::new(192, 0, 2, 1), 9)).ok()?;
            match s.local_addr().ok()?.ip() {
                std::net::IpAddr::V4(ip) => Some(ip),
                _ => None,
            }
        });
    way.filter(|ip| net.own.contains(ip))
        .or_else(|| net.own.iter().find(|ip| ip.is_private()).copied())
        .or_else(|| net.own.first().copied())
}
fn answer(mut phone: TcpStream, shared: &Shared) -> io::Result<()> {
    wifi::patient(&phone, Duration::from_secs(4))?;
    let mut head = vec![];
    let mut byte = [0];
    // ponytail: one byte at a time is slow, but a request is only a few hundred bytes long.
    while !head.ends_with(b"\r\n\r\n") {
        if head.len() > 8192 {
            return reply(&mut phone, "431 Too Large", "text/plain", b"");
        }
        phone.read_exact(&mut byte)?;
        head.push(byte[0])
    }
    let head = String::from_utf8_lossy(&head);
    let mut lines = head.lines();
    let mut first = lines.next().unwrap_or_default().split(' ');
    let (way, path) = (first.next().unwrap_or(""), first.next().unwrap_or(""));
    let inside = path
        .strip_prefix('/')
        .and_then(|p| p.strip_prefix(shared.secret.as_str()))
        .and_then(|p| p.strip_prefix('/'))
        .map(|p| p.split('?').next().unwrap_or(""));
    match (way, inside) {
        ("GET", Some("")) => reply(
            &mut phone,
            "200 OK",
            "text/html; charset=utf-8",
            PAGE.as_bytes(),
        ),
        ("GET", Some("state")) => {
            let state = shared.state.lock().unwrap_or_else(|e| e.into_inner());
            let mut state = state.clone();
            // A picture on this computer gets an address on this page.
            if let Some(file) = state["cover"].as_str().filter(|c| c.starts_with("file:")) {
                let name = file.rsplit('/').next().unwrap_or_default();
                state["cover"] = json!(format!("cover?{name}"))
            }
            reply(
                &mut phone,
                "200 OK",
                "application/json",
                state.to_string().as_bytes(),
            )
        }
        ("GET", Some("cover")) => {
            let state = shared.state.lock().unwrap_or_else(|e| e.into_inner());
            let file = state["cover"].as_str().unwrap_or_default().to_owned();
            drop(state);
            let file = reqwest::Url::parse(&file)
                .ok()
                .and_then(|u| u.to_file_path().ok());
            match file.and_then(|f| fs::read(f).ok()) {
                Some(data) => reply(&mut phone, "200 OK", "image/*", &data),
                None => reply(&mut phone, "404 Not Found", "text/plain", b""),
            }
        }
        ("POST", Some("do")) => {
            let size = lines.find_map(|l| {
                let (name, value) = l.split_once(':')?;
                name.eq_ignore_ascii_case("content-length")
                    .then(|| value.trim().parse::<usize>().ok())?
            });
            let mut body = vec![0; size.unwrap_or(0).min(256)];
            phone.read_exact(&mut body)?;
            let done = serde_json::from_slice::<Value>(&body)
                .ok()
                .and_then(|v| allowed(&v));
            match done {
                Some(press) => {
                    let send = shared.presses.lock().unwrap_or_else(|e| e.into_inner());
                    let _ = send.send(press);
                    reply(&mut phone, "204 No Content", "text/plain", b"")
                }
                None => reply(&mut phone, "400 Bad Request", "text/plain", b""),
            }
        }
        _ => reply(&mut phone, "404 Not Found", "text/plain", b""),
    }
}
/// A phone can work the player. Everything else in the app stays out of its reach.
fn allowed(v: &Value) -> Option<(String, Value)> {
    let action = v["action"].as_str()?;
    let number = v["value"].as_f64();
    let value = match action {
        "toggle" | "next" | "previous" | "shuffle" | "repeat" | "like" => Value::Null,
        "seek" => json!(number?.clamp(0.0, 1e6)),
        "volume" => json!(number?.clamp(0.0, 1.0)),
        "at" => json!(number.filter(|n| *n >= 0.0 && *n < 1e6)? as u64),
        _ => return None,
    };
    Some((action.into(), value))
}
fn reply(to: &mut TcpStream, status: &str, kind: &str, body: &[u8]) -> io::Result<()> {
    // The page may show covers from the web, but nothing else and nobody else may use it.
    let head = format!(
        "HTTP/1.1 {status}\r\nContent-Type: {kind}\r\nContent-Length: {}\r\nConnection: close\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nContent-Security-Policy: default-src 'none'; img-src 'self' https:; connect-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; form-action 'none'; base-uri 'none'\r\n\r\n",
        body.len()
    );
    to.write_all(head.as_bytes())?;
    to.write_all(body)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_the_address_from_the_code_works() {
        let net = wifi::Net {
            name: "Desk".into(),
            reach: vec![Ipv4Addr::LOCALHOST],
            own: vec![Ipv4Addr::LOCALHOST],
            port: 47221,
        };
        let remote = Remote::open(&net).unwrap();
        let (host, secret) = remote.url["http://".len()..].split_once('/').unwrap();
        let ask = |what: &str, body: &str| {
            let mut s = TcpStream::connect(host).unwrap();
            let size = body.len();
            write!(
                s,
                "{what} HTTP/1.1\r\nHost: x\r\ncontent-length: {size}\r\n\r\n{body}"
            )
            .unwrap();
            let mut out = String::new();
            let _ = s.read_to_string(&mut out);
            out
        };
        assert!(ask("GET / ", "").starts_with("HTTP/1.1 404"));
        let wrong = format!("GET /{}0/state", &secret[..secret.len() - 2]);
        assert!(ask(&wrong, "").starts_with("HTTP/1.1 404"));
        assert!(ask(&format!("GET /{secret}"), "").contains("Nitrogen"));
        remote.show(json!({"title": "A song", "cover": "file:///C:/none/a%20b.jpg"}));
        let state = ask(&format!("GET /{secret}state"), "");
        assert!(
            state.contains("A song") && state.contains("cover?a%20b.jpg") && !state.contains("C:")
        );
        let press = |body: &str| ask(&format!("POST /{secret}do"), body);
        assert!(press(r#"{"action":"volume","value":7}"#).starts_with("HTTP/1.1 204"));
        assert_eq!(
            remote.presses.try_recv().unwrap(),
            ("volume".into(), json!(1.0))
        );
        for bad in [
            r#"{"action":"restore","value":"x"}"#,
            r#"{"action":"seek"}"#,
            "no",
        ] {
            assert!(press(bad).starts_with("HTTP/1.1 400"), "{bad}");
        }
        assert!(remote.presses.try_recv().is_err());
        let code = remote.code();
        assert!(code.len() > 20 && code.iter().all(|row| row.len() == code.len()));
    }
}
