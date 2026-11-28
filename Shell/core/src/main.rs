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
                    | Command::CopyLink { .. } => false,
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
                let mut response = state.dispatch(command, now);
                if persist
                    && response.error.is_none()
                    && !private
                    && let Some(path) = &session
                    && let Err(error) = save(path, &state)
                {
                    response.error = Some(format!("Session could not be saved: {error}"));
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
