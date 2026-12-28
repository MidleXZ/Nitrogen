//! Copies music between two computers on one network, without a server in between.
//! The sender shows a one-time code. It finds nothing on its own: the receiver asks the network who is
//! sending, then both prove they know the code by encrypting with a key made from it.
use super::Value;
use ring::{
    aead::{Aad, LessSafeKey, Nonce, UnboundKey, AES_256_GCM, NONCE_LEN},
    pbkdf2,
    rand::{SecureRandom, SystemRandom},
};
use std::{
    collections::HashSet,
    io::{self, Read, Write},
    net::{Ipv4Addr, SocketAddr, TcpListener, TcpStream, UdpSocket},
    num::NonZeroU32,
    sync::atomic::{AtomicBool, Ordering::Relaxed},
    thread::sleep,
    time::{Duration, Instant},
};

const PORT: u16 = 47126;
const ASK: &[u8] = b"nitrogen-copy?1";
const HERE: &[u8] = b"nitrogen-copy!1";
const SALT: usize = 16;
const MOST_BYTES: usize = 64 * 1024 * 1024;
const PATIENCE: Duration = Duration::from_secs(10);
/// 32 signs that are hard to mix up. O, I and L are read as the digits they look like.
const SIGNS: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";

/// What the interface knows about this computer: its name and the broadcast address of each network.
pub struct Net {
    pub name: String,
    pub reach: Vec<Ipv4Addr>,
    pub port: u16,
}
impl From<&Value> for Net {
    fn from(v: &Value) -> Self {
        let reach = v["reach"].as_array().into_iter().flatten();
        Self {
            name: v["name"].as_str().unwrap_or_default().into(),
            reach: reach.filter_map(|a| a.as_str()?.parse().ok()).collect(),
            port: PORT,
        }
    }
}
impl Net {
    /// Without a network, as in a review run, nothing outside this computer may connect.
    fn listen(&self) -> Ipv4Addr {
        if self.reach.iter().all(Ipv4Addr::is_loopback) {
            Ipv4Addr::LOCALHOST
        } else {
            Ipv4Addr::UNSPECIFIED
        }
    }
}

fn random<const N: usize>() -> [u8; N] {
    let mut out = [0; N];
    SystemRandom::new()
        .fill(&mut out)
        .expect("the system gives random numbers");
    out
}
pub fn code() -> String {
    let signs = random::<8>().map(|b| SIGNS[b as usize % 32] as char);
    signs.iter().collect()
}
fn tidy(code: &str) -> String {
    let signs = code.chars().filter(char::is_ascii_alphanumeric);
    signs
        .map(|c| match c.to_ascii_uppercase() {
            'O' => '0',
            'I' | 'L' => '1',
            c => c,
        })
        .collect()
}

struct Lock(LessSafeKey);
impl Lock {
    /// Slow on purpose, so a recorded copy cannot be opened by trying every code.
    fn new(code: &str, salt: &[u8]) -> Self {
        let mut key = [0; 32];
        let rounds = NonZeroU32::new(600_000).unwrap();
        pbkdf2::derive(
            pbkdf2::PBKDF2_HMAC_SHA256,
            rounds,
            salt,
            tidy(code).as_bytes(),
            &mut key,
        );
        Self(LessSafeKey::new(
            UnboundKey::new(&AES_256_GCM, &key).unwrap(),
        ))
    }
    /// The part says which step this is, so one message cannot stand in for another.
    fn put(&self, to: &mut TcpStream, part: &[u8], data: &[u8]) -> io::Result<()> {
        let nonce = random::<NONCE_LEN>();
        let mut data = data.to_vec();
        let own = Nonce::assume_unique_for_key(nonce);
        self.0
            .seal_in_place_append_tag(own, Aad::from(part), &mut data)
            .map_err(|_| io::ErrorKind::InvalidInput)?;
        to.write_all(&(data.len() as u32).to_be_bytes())?;
        to.write_all(&nonce)?;
        to.write_all(&data)
    }
    fn take(&self, from: &mut TcpStream, part: &[u8], most: usize) -> io::Result<Vec<u8>> {
        let (mut size, mut nonce) = ([0; 4], [0; NONCE_LEN]);
        from.read_exact(&mut size)?;
        let size = u32::from_be_bytes(size) as usize;
        if size > most {
            return Err(io::ErrorKind::InvalidData.into());
        }
        from.read_exact(&mut nonce)?;
        // Room is made as data arrives, not for the size a stranger claims.
        let mut data = vec![];
        from.take(size as u64).read_to_end(&mut data)?;
        if data.len() != size {
            return Err(io::ErrorKind::UnexpectedEof.into());
        }
        let nonce = Nonce::assume_unique_for_key(nonce);
        let size = self
            .0
            .open_in_place(nonce, Aad::from(part), &mut data)
            .map_err(|_| io::ErrorKind::PermissionDenied)?
            .len();
        data.truncate(size);
        Ok(data)
    }
}
fn patient(s: &TcpStream) -> io::Result<()> {
    s.set_nonblocking(false)?;
    s.set_read_timeout(Some(PATIENCE))?;
    s.set_write_timeout(Some(PATIENCE))
}
fn called(name: Vec<u8>) -> String {
    let name = String::from_utf8_lossy(&name);
    let name = name.chars().filter(|c| !c.is_control()).take(40);
    name.collect()
}

fn give(mut to: TcpStream, lock: &Lock, music: &[u8]) -> io::Result<String> {
    patient(&to)?;
    let name = match lock.take(&mut to, b"ask", 1024) {
        Ok(name) => called(name),
        Err(e) => {
            to.write_all(b"n")?;
            return Err(e);
        }
    };
    to.write_all(b"y")?;
    lock.put(&mut to, b"music", music)?;
    lock.take(&mut to, b"done", 1024)?;
    Ok(name)
}
/// Waits until one computer with the code has the music, and returns its name.
pub fn send(net: &Net, code: &str, music: &[u8], stop: &AtomicBool) -> Result<String, String> {
    if music.len() > MOST_BYTES - 1024 {
        return Err("Your library is too large to send this way. Use a backup instead.".into());
    }
    let open = || -> io::Result<_> {
        let at = (net.listen(), net.port);
        let (door, ear) = (TcpListener::bind(at)?, UdpSocket::bind(at)?);
        door.set_nonblocking(true)?;
        ear.set_nonblocking(true)?;
        Ok((door, ear))
    };
    let (door, ear) = open().map_err(|_| {
        "Could not start sending. Check whether another app or copy of Nitrogen is in the way."
    })?;
    let salt = random::<SALT>();
    let lock = Lock::new(code, &salt);
    let here = [HERE, &salt].concat();
    let mut heard = [0; 64];
    while !stop.load(Relaxed) {
        while let Ok((n, from)) = ear.recv_from(&mut heard) {
            if &heard[..n] == ASK {
                let _ = ear.send_to(&here, from);
            }
        }
        if let Ok((to, _)) = door.accept() {
            if let Ok(name) = give(to, &lock, music) {
                return Ok(name);
            }
        }
        sleep(Duration::from_millis(50))
    }
    Err(String::new())
}

enum Miss {
    Code,
    Lost,
}
fn fetch(from: SocketAddr, lock: &Lock, name: &str) -> Result<Vec<u8>, Miss> {
    let lost = |_: io::Error| Miss::Lost;
    let mut s = TcpStream::connect_timeout(&from, Duration::from_secs(3)).map_err(lost)?;
    patient(&s).map_err(lost)?;
    lock.put(&mut s, b"ask", name.as_bytes()).map_err(lost)?;
    let mut known = [0];
    s.read_exact(&mut known).map_err(lost)?;
    if &known != b"y" {
        return Err(Miss::Code);
    }
    let music = lock.take(&mut s, b"music", MOST_BYTES).map_err(lost)?;
    // The music is here, even if the other side never hears that.
    let _ = lock.put(&mut s, b"done", b"");
    Ok(music)
}
/// Looks for the computer that shows this code and takes its music.
pub fn receive(
    net: &Net,
    code: &str,
    stop: &AtomicBool,
    found: impl Fn(),
) -> Result<Vec<u8>, String> {
    const NOBODY: &str = "No computer that is sending was found. Check that both are on the same Wi-Fi and that the code is still shown there. If a firewall asks about Nitrogen, allow it.";
    let ear = UdpSocket::bind((net.listen(), 0)).map_err(|_| NOBODY)?;
    let ready = ear
        .set_broadcast(true)
        .and(ear.set_read_timeout(Some(Duration::from_millis(400))));
    ready.map_err(|_| NOBODY)?;
    let mut why = NOBODY;
    let mut tried = HashSet::new();
    let mut end = Instant::now() + Duration::from_secs(12);
    let mut heard = [0; 64];
    while Instant::now() < end && !stop.load(Relaxed) {
        for to in &net.reach {
            let _ = ear.send_to(ASK, (*to, net.port));
        }
        while let Ok((n, from)) = ear.recv_from(&mut heard) {
            let Some(salt) = heard[..n].strip_prefix(HERE).filter(|s| s.len() == SALT) else {
                continue;
            };
            if !tried.insert((from, salt.to_vec())) {
                continue;
            }
            found();
            match fetch(from, &Lock::new(code, salt), &net.name) {
                Ok(music) => return Ok(music),
                Err(Miss::Code) => {
                    why = "That code does not match. Check it on the other computer and try again."
                }
                Err(Miss::Lost) => {
                    why = "The connection to the other computer was lost. Nothing was changed."
                }
            }
            // Someone else may be sending as well, but there is no need to wait long.
            end = end.min(Instant::now() + Duration::from_secs(2));
        }
    }
    Err(why.into())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{sync::Arc, thread};

    #[test]
    fn music_only_goes_to_the_one_with_the_code() {
        let net = |name: &str| Net {
            name: name.into(),
            reach: vec![Ipv4Addr::LOCALHOST],
            port: 47199,
        };
        let stop = Arc::new(AtomicBool::new(false));
        // Larger than one read, so a copy that arrives in pieces is covered as well.
        let music = (0..3_000_000u32).map(|i| i as u8).collect::<Vec<_>>();
        let (data, halt) = (music.clone(), stop.clone());
        let sender = thread::spawn(move || send(&net("Desk"), "ABCD0123", &data, &halt));
        let get = |code: &str| receive(&net("Lap\ntop"), code, &AtomicBool::new(false), || ());
        assert!(get("ABCD0124").unwrap_err().contains("does not match"));
        // A stranger that sends nonsense does not end the sending.
        let mut noise = TcpStream::connect((Ipv4Addr::LOCALHOST, 47199)).unwrap();
        noise.write_all(&[255; 64]).unwrap();
        assert!(get(" abcd-o1 23").unwrap() == music);
        assert_eq!(sender.join().unwrap().unwrap(), "Laptop");

        stop.store(true, Relaxed);
        assert!(send(&net("Desk"), "ABCD0123", b"", &stop).is_err());
        assert!(get("ABCD0123").unwrap_err().contains("No computer"));
        assert!(code().len() == 8 && tidy(&code()).len() == 8);
    }
}
