//! Optional per-present measurements, also available in release builds.
//! `VICTORY_FRAME_TRACE=<csv>` must name a new file outside the repository.
//! A bounded queue keeps disk IO off the presenting thread. Missing records
//! are counted explicitly so a trace with overflow is not mistaken for smooth
//! gameplay. These are application present intervals, not display scanout.
use std::io::{BufWriter, Write};
use std::sync::mpsc::{SyncSender, TrySendError};
use std::time::Instant;

pub(crate) struct Trace {
    to: SyncSender<(u64, u64, u64, u64)>,
    start: Instant,
    last: Option<(Instant, u64)>,
    lost: u64,
}

impl Trace {
    pub(crate) fn open() -> Option<Self> {
        let path = std::path::PathBuf::from(std::env::var_os("VICTORY_FRAME_TRACE")?);
        if let Err(error) = victory_core::ensure_outside_repo(&path) {
            tracing::warn!(%error, "frame trace path rejected");
            return None;
        }
        let file = match std::fs::OpenOptions::new().write(true).create_new(true).open(&path) {
            Ok(file) => file,
            Err(error) => {
                tracing::warn!(%error, "frame trace could not be created (existing files are preserved)");
                return None;
            }
        };
        let (to, from) = std::sync::mpsc::sync_channel::<(u64, u64, u64, u64)>(4096);
        let writer = std::thread::Builder::new().name("victory-frame-trace".into()).spawn(move || {
            let write = || -> std::io::Result<()> {
                let mut out = BufWriter::new(file);
                writeln!(out, "elapsed_us,frame_us,draws,trace_records_lost,local_budget_bytes,local_used_bytes,nonlocal_used_bytes,physical_free_bytes")?;
                let mut sampled = Instant::now();
                let mut memory = [0u64; 4];
                for (elapsed, delta, draws, lost) in from {
                    if sampled.elapsed().as_secs() >= 1 || memory[0] == 0 {
                        if let Some([budget, used, _, shared]) = crate::host::host().and_then(|h| h.video_memory()) {
                            memory = [budget, used, shared, crate::host::available_physical_ram().unwrap_or(0)];
                        }
                        sampled = Instant::now();
                        out.flush()?;
                    }
                    writeln!(out, "{elapsed},{delta},{draws},{lost},{},{},{},{}", memory[0], memory[1], memory[2], memory[3])?;
                }
                out.flush()
            };
            if let Err(error) = write() {
                tracing::warn!(%error, "frame trace writer stopped");
            }
        });
        if let Err(error) = writer {
            tracing::warn!(%error, "frame trace thread could not start");
            return None;
        }
        Some(Self { to, start: Instant::now(), last: None, lost: 0 })
    }

    pub(crate) fn pause(&mut self) {
        self.last = None;
    }

    pub(crate) fn present(&mut self) {
        let now = Instant::now();
        let drawn = crate::draw::drawn();
        if let Some((last, previous_drawn)) = self.last.replace((now, drawn)) {
            let row = (
                now.duration_since(self.start).as_micros() as u64,
                now.duration_since(last).as_micros() as u64,
                drawn.saturating_sub(previous_drawn),
                self.lost,
            );
            match self.to.try_send(row) {
                Ok(()) => {}
                Err(TrySendError::Full(_)) | Err(TrySendError::Disconnected(_)) => self.lost += 1,
            }
        }
    }
}
