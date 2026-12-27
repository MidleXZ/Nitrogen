//! Media controls of the system: the Windows media panel and lock screen, MPRIS on Linux and Now Playing on macOS.
use super::library::Song;
use souvlaki::{
    MediaControlEvent as Event, MediaControls, MediaMetadata, MediaPlayback, MediaPosition,
    PlatformConfig, SeekDirection,
};
use std::{ffi::c_void, sync::mpsc, thread, time::Duration};

pub enum Press {
    Play,
    Pause,
    Toggle,
    Next,
    Previous,
    By(f64),
    To(f64),
}
/// The system object stays on its own thread. It cannot be shared on every platform.
pub struct Controls {
    show: mpsc::Sender<(Option<Song>, bool, f64)>,
    pub presses: mpsc::Receiver<Press>,
    shown: (String, bool, f64),
}
impl Controls {
    pub fn new(window: usize) -> Self {
        let (show, rx) = mpsc::channel::<(Option<Song>, bool, f64)>();
        let (tx, presses) = mpsc::channel();
        thread::spawn(move || {
            let config = PlatformConfig {
                dbus_name: "nitrogen",
                display_name: "Nitrogen",
                hwnd: (window != 0).then_some(window as *mut c_void),
            };
            let Ok(mut controls) = MediaControls::new(config) else {
                return;
            };
            let attached = controls.attach(move |event| {
                let step = |d, by: f64| match d {
                    SeekDirection::Forward => by,
                    SeekDirection::Backward => -by,
                };
                let press = match event {
                    Event::Play => Press::Play,
                    Event::Pause | Event::Stop => Press::Pause,
                    Event::Toggle => Press::Toggle,
                    Event::Next => Press::Next,
                    Event::Previous => Press::Previous,
                    Event::Seek(d) => Press::By(step(d, 10.0)),
                    Event::SeekBy(d, by) => Press::By(step(d, by.as_secs_f64())),
                    Event::SetPosition(at) => Press::To(at.0.as_secs_f64()),
                    _ => return,
                };
                let _ = tx.send(press);
            });
            if attached.is_err() {
                return;
            }
            let mut known = String::new();
            while let Ok((song, playing, position)) = rx.recv() {
                let id = song.as_ref().map(|s| s.id.clone()).unwrap_or_default();
                if id != known {
                    let _ = controls.set_metadata(match &song {
                        Some(s) => MediaMetadata {
                            title: Some(&s.title),
                            artist: Some(&s.artist),
                            album: Some(s.album.as_str()).filter(|a| !a.is_empty()),
                            cover_url: Some(s.cover.as_str()).filter(|c| c.starts_with("https://")),
                            duration: s.duration.map(Duration::from_millis),
                        },
                        None => MediaMetadata::default(),
                    });
                    known = id;
                }
                let progress = Some(MediaPosition(Duration::from_secs_f64(position)));
                let _ = controls.set_playback(match (&song, playing) {
                    (None, _) => MediaPlayback::Stopped,
                    (_, true) => MediaPlayback::Playing { progress },
                    (_, false) => MediaPlayback::Paused { progress },
                });
            }
        });
        Self {
            show,
            presses,
            shown: (String::new(), false, 0.0),
        }
    }
    /// The system counts on by itself, so only changes, seeks and an occasional correction are sent.
    pub fn follow(&mut self, song: Option<&Song>, playing: bool, position: f64) {
        let id = song.map(|s| s.id.as_str()).unwrap_or_default();
        let moved = position - self.shown.2;
        if self.shown.0 == id && self.shown.1 == playing && (0.0..5.0).contains(&moved) {
            return;
        }
        self.shown = (id.to_owned(), playing, position);
        let _ = self.show.send((song.cloned(), playing, position.max(0.0)));
    }
}
