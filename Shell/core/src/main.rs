// SPDX-License-Identifier: BSD-2-Clause
//! Line-delimited local IPC. No network, telemetry, shell execution or page-script bridge.
#![forbid(unsafe_code)]
use kyo_core::{Command, Response, State};
use std::{
    fs::{self, OpenOptions},
    io::{self, BufRead, Read, Write},
    path::{Path, PathBuf},
    time::{SystemTime, UNIX_EPOCH},
};

fn ensure_session_directory(path: &Path) -> Result<(), Box<dyn std::error::Error>> {
    if path.exists() {
        let metadata = fs::symlink_metadata(path)?;
        if metadata.file_type().is_symlink() || !metadata.is_dir() {
            return Err("Unsafe session directory".into());
        }
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            if metadata.permissions().mode() & 0o077 != 0 {
                return Err(
                    "Session directory must be private (mode 0700); choose a dedicated profile directory".into(),
                );
            }
        }
        return Ok(());
    }
    let mut builder = fs::DirBuilder::new();
    builder.recursive(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::DirBuilderExt;
        builder.mode(0o700);
    }
    builder.create(path)?;
    Ok(())
}

fn save(path: &Path, state: &State) -> Result<(), Box<dyn std::error::Error>> {
    if state.private {
        return Ok(());
    }
    let parent = path.parent().ok_or("Session path has no parent")?;
    ensure_session_directory(parent)?;
    let temp = path.with_extension(format!("{}.tmp", std::process::id()));
    let mut options = OpenOptions::new();
    options.write(true).create_new(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        options.mode(0o600);
    }
    let mut file = options.open(&temp)?;
    let result = (|| -> Result<(), Box<dyn std::error::Error>> {
        serde_json::to_writer(&mut file, state)?;
        file.sync_all()?;
        fs::rename(&temp, path)?;
        fs::File::open(parent)?.sync_all()?;
        Ok(())
    })();
    if result.is_err() {
        let _ = fs::remove_file(&temp);
    }
    result
}
// One pending snapshot replaces older pending snapshots; disk latency never
// queues unbounded session copies or blocks the command-response loop.
#[derive(Default)]
struct PendingSession {
    state: Option<State>,
    stopping: bool,
}
struct SessionWriter {
    shared: std::sync::Arc<(std::sync::Mutex<PendingSession>, std::sync::Condvar)>,
    worker: Option<std::thread::JoinHandle<()>>,
}
impl SessionWriter {
    fn new(path: PathBuf) -> Self {
        use std::sync::{Arc, Condvar, Mutex};
        let shared = Arc::new((Mutex::new(PendingSession::default()), Condvar::new()));
        let pending = Arc::clone(&shared);
        let worker = std::thread::spawn(move || {
            let (lock, wake) = &*pending;
            loop {
                let mut next = lock.lock().expect("session writer lock");
                while next.state.is_none() && !next.stopping {
                    next = wake.wait(next).expect("session writer wait");
                }
                if next.state.is_none() && next.stopping {
                    break;
                }
                // A fixed short batching window also bounds the delay during
                // continuous activity. Shutdown skips it and flushes immediately.
                let (mut next, _) = wake
                    .wait_timeout_while(next, std::time::Duration::from_millis(75), |next| !next.stopping)
                    .expect("session writer batching wait");
                let state = next.state.take();
                drop(next);
                if let Some(state) = state {
                    if let Err(error) = save(&path, &state) {
                        // The native bridge observes stderr and surfaces this error.
                        eprintln!("Session could not be saved: {error}");
                    }
                }
            }
        });
        Self {
            shared,
            worker: Some(worker),
        }
    }
    fn schedule(&self, state: &State) {
        let (lock, wake) = &*self.shared;
        lock.lock().expect("session writer lock").state = Some(state.clone());
        wake.notify_one();
    }
}
impl Drop for SessionWriter {
    fn drop(&mut self) {
        let (lock, wake) = &*self.shared;
        lock.lock().expect("session writer lock").stopping = true;
        wake.notify_one();
        if let Some(worker) = self.worker.take() {
            if worker.join().is_err() {
                eprintln!("Session writer stopped unexpectedly");
            }
        }
    }
}

fn run() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let private = args.iter().any(|a| a == "--private");
    let compact_queries = args.iter().any(|a| a == "--compact-queries");
    let session: Option<PathBuf> = args
        .iter()
        .position(|a| a == "--session")
        .map(|i| args.get(i + 1).map(PathBuf::from).ok_or("Missing session path"))
        .transpose()?;
    // Lock a separate inode: atomic replacement of the session must not release the lock.
    let _session_lock = if !private {
        if let Some(path) = &session {
            let parent = path.parent().ok_or("Session path has no parent")?;
            ensure_session_directory(parent)?;
            let lock_path = path.with_extension("lock");
            if fs::symlink_metadata(&lock_path).is_ok_and(|m| m.file_type().is_symlink()) {
                return Err("Unsafe session lock".into());
            }
            let mut options = OpenOptions::new();
            options.read(true).write(true).create(true).truncate(false);
            #[cfg(unix)]
            {
                use std::os::unix::fs::OpenOptionsExt;
                options.mode(0o600);
            }
            let lock = options.open(lock_path)?;
            lock.try_lock()?;
            Some(lock)
        } else {
            None
        }
    } else {
        None
    };
    let mut state = State::default();
    if !private
        && let Some(path) = &session
        && path.exists()
    {
        if fs::symlink_metadata(path)?.file_type().is_symlink() || fs::metadata(path)?.len() > 16 * 1024 * 1024 {
            return Err("Unsafe session file".into());
        }
        state = serde_json::from_slice(&fs::read(path)?)?;
        state.validate()?;
        state.consolidate_new_tabs();
        for t in &mut state.tabs {
            t.loading = false;
            t.sleeping = true;
        }
    }
    if !state.preferences.restore_session {
        state.tabs.clear();
        state.closed.clear();
        state.split.clear();
        state.split_sizes.clear();
        state.split_layouts.clear();
        state.active_tab = 0;
        let response = state.dispatch(Command::NewTab { input: String::new() }, 0);
        if let Some(error) = response.error {
            return Err(error.into());
        }
    }
    state.private = private;
    let session_writer = session
        .as_ref()
        .filter(|_| !private)
        .map(|path| SessionWriter::new(path.clone()));
    let mut stdout = io::BufWriter::new(io::stdout().lock());
    let mut initial = serde_json::to_value(Response {
        rejected_native_tab: None,
        state: state.clone(),
        can_undo_bookmark: !state.deleted_bookmarks.is_empty(),
        shortcut_catalog: kyo_core::shortcuts::catalog(&state.preferences.custom_bindings),
        effects: vec![],
        suggestions: vec![],
        query: false,
        error: None,
    })?;
    // Static UI definitions share the initial handshake, preserving one response
    // per command and avoiding retransmission on every page metadata update.
    initial["presentation"] = serde_json::to_value(kyo_core::presentation::contract())?;
    serde_json::to_writer(&mut stdout, &initial)?;
    writeln!(stdout)?;
    stdout.flush()?;
    let stdin = io::stdin();
    let mut reader = stdin.lock();
    loop {
        let mut line = Vec::new();
        let n = reader.by_ref().take(1024 * 1024 + 1).read_until(b'\n', &mut line)?;
        if n == 0 {
            break;
        }
        if n > 1024 * 1024 {
            return Err("IPC message exceeds 1 MiB".into());
        }
        let now = SystemTime::now().duration_since(UNIX_EPOCH)?.as_secs();
        let parsed = serde_json::from_slice::<Command>(&line);
        let mut response = match parsed {
            Ok(Command::Query { text }) if compact_queries => {
                serde_json::to_writer(
                    &mut stdout,
                    &serde_json::json!({
                        "query": true,
                        "suggestions": state.query(&text),
                        "query_text": text,
                        "effects": [],
                        "error": null,
                    }),
                )?;
                writeln!(stdout)?;
                stdout.flush()?;
                continue;
            }
            Ok(command) => {
                let persist = match &command {
                    Command::Query { .. }
                    | Command::RequestClose { .. }
                    | Command::Peek { .. }
                    | Command::DetachTab { .. }
                    | Command::CloseTabs { .. }
                    | Command::SleepTabs { .. }
                    | Command::ClearSpaceTabs
                    | Command::RequestSleep { .. }
                    | Command::Native { .. }
                    | Command::CopyValue { .. }
                    | Command::CopyLink { .. }
                    | Command::CopyLinks { .. } => false,
                    Command::EngineSession { id, history } => state
                        .tabs
                        .iter()
                        .any(|tab| tab.id == *id && tab.session_history.as_deref() != Some(history.as_str())),
                    Command::EngineUpdate {
                        id,
                        url,
                        title,
                        loading,
                    } => state.tabs.iter().any(|tab| {
                        tab.id == *id && (tab.url != *url || tab.title != *title || tab.loading != *loading)
                    }),
                    Command::EnginePresence { id, sleeping } => {
                        state.tabs.iter().any(|tab| tab.id == *id && tab.sleeping != *sleeping)
                    }
                    Command::CloseTab { id } => state.tabs.iter().any(|tab| tab.id == *id),
                    _ => true,
                };
                let response = state.dispatch(command, now);
                if persist && response.error.is_none() {
                    if let Some(writer) = &session_writer {
                        writer.schedule(&state);
                    }
                }
                response
            }
            Err(error) => Response {
                rejected_native_tab: None,
                state: state.clone(),
                can_undo_bookmark: !state.deleted_bookmarks.is_empty(),
                shortcut_catalog: kyo_core::shortcuts::catalog(&state.preferences.custom_bindings),
                effects: vec![],
                suggestions: vec![],
                query: false,
                error: Some(format!("Invalid command: {error}")),
            },
        };
        // Private mode never serializes persistent browsing collections.
        if private {
            response.state.history.clear();
            response.state.closed.clear();
        }
        serde_json::to_writer(&mut stdout, &response)?;
        writeln!(stdout)?;
        stdout.flush()?;
    }
    Ok(())
}
fn main() {
    if let Err(error) = run() {
        eprintln!("Kyo core: {error}");
        std::process::exit(1);
    }
}

#[cfg(test)]
mod persistence_tests {
    use super::*;
    #[test]
    fn queued_session_flushes_latest_snapshot_on_shutdown() {
        let unique = SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_nanos();
        let directory = std::env::temp_dir().join(format!("kyo-session-writer-{}-{unique}", std::process::id()));
        let path = directory.join("session.json");
        let mut state = State::default();
        {
            let writer = SessionWriter::new(path.clone());
            for index in 0..301 {
                state.preferences.sidebar_visible = index % 2 == 0;
                writer.schedule(&state);
            }
        }
        let restored: State = serde_json::from_slice(&fs::read(&path).unwrap()).unwrap();
        restored.validate().unwrap();
        assert_eq!(restored.preferences.sidebar_visible, state.preferences.sidebar_visible);
        assert_eq!(restored.active_tab, state.active_tab);
        assert!(
            fs::read_dir(&directory).unwrap().all(|entry| !entry
                .unwrap()
                .file_name()
                .to_string_lossy()
                .ends_with(".tmp"))
        );
        fs::remove_dir_all(directory).unwrap();
    }
}
