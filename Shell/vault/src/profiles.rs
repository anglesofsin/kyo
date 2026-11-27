// SPDX-License-Identifier: BSD-2-Clause
use crate::{err, field};
use serde_json::{Value, json};
use std::{
    fs,
    io::Write,
    os::unix::fs::{OpenOptionsExt, PermissionsExt},
    path::{Path, PathBuf},
};
fn name(value: &str) -> bool {
    !value.is_empty()
        && value.len() <= 80
        && value
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-' || b == b'_')
}
fn base(v: &Value, key: &str) -> Result<PathBuf, String> {
    let p = PathBuf::from(field(&v["roots"], key)?);
    if !p.is_absolute() {
        return Err(err("invalid_profile_root"));
    }
    Ok(p.join("Kyo").join("Profiles"))
}
fn safe_directory(path: &Path) -> Result<(), String> {
    if fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink()) {
        Err(err("unsafe_storage"))
    } else {
        Ok(())
    }
}
pub fn run(v: &Value) -> Result<Value, String> {
    let data = base(v, "data")?;
    safe_directory(&data)?;
    let op = field(v, "op")?;
    if op == "profiles.list" {
        let mut entries = vec![];
        if let Ok(dirs) = fs::read_dir(&data) {
            for dir in dirs {
                let dir = dir.map_err(|_| err("profile_read_failed"))?;
                let id = dir.file_name().to_string_lossy().into_owned();
                if !name(&id) || !dir.file_type().map_err(|_| err("profile_read_failed"))?.is_dir() {
                    continue;
                }
                let display = fs::read_to_string(dir.path().join("display-name.txt")).unwrap_or_else(|_| id.clone());
                entries.push(json!({"id":id,"name":display}));
            }
        }
        return Ok(json!({"entries":entries}));
    }
    let id = field(v, "id")?;
    if !name(id) {
        return Err(err("invalid_profile"));
    }
    let path = data.join(id);
    safe_directory(&path)?;
    if op == "profiles.rename" {
        if !path.is_dir() {
            return Err(err("profile_not_found"));
        }
        let display = field(v, "name")?.trim();
        if display.is_empty() || display.len() > 256 || display.chars().any(char::is_control) {
            return Err(err("invalid_profile_name"));
        }
        let tmp = path.join(format!(".display-name-{}.tmp", std::process::id()));
        let mut f = fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .mode(0o600)
            .open(&tmp)
            .map_err(|_| err("profile_write_failed"))?;
        f.write_all(display.as_bytes())
            .and_then(|_| f.sync_all())
            .and_then(|_| fs::rename(&tmp, path.join("display-name.txt")))
            .map_err(|_| err("profile_write_failed"))?;
        return Ok(json!({}));
    }
    if op != "profiles.delete" {
        return Err(err("unknown_operation"));
    }
    if !path.is_dir() {
        return Err(err("profile_not_found"));
    }
    let active = PathBuf::from(field(v, "active_data")?);
    if fs::canonicalize(&path).ok() == fs::canonicalize(&active).ok() {
        return Err(err("profile_in_use"));
    }
    let runtime = base(v, "runtime")?.join(id);
    safe_directory(&runtime)?;
    fs::create_dir_all(&runtime).map_err(|_| err("profile_write_failed"))?;
    let lock = fs::OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .mode(0o600)
        .open(runtime.join("startup.lock"))
        .map_err(|_| err("profile_in_use"))?;
    lock.try_lock().map_err(|_| err("profile_in_use"))?;
    if runtime.join("Ladybird.socket").exists() {
        return Err(err("profile_in_use"));
    }
    // Keep recoverable data outside the active profile list rather than erasing it.
    let tag = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_err(|_| err("clock_error"))?
        .as_nanos();
    let mut moved: Vec<(PathBuf, PathBuf)> = vec![];
    for key in ["config", "cache", "data"] {
        let root = base(v, key)?;
        let source = root.join(id);
        safe_directory(&source)?;
        if !source.exists() {
            continue;
        }
        let trash = root.parent().ok_or("invalid_profile_root")?.join("DeletedProfiles");
        safe_directory(&trash)?;
        fs::create_dir_all(&trash).map_err(|_| err("profile_write_failed"))?;
        fs::set_permissions(&trash, fs::Permissions::from_mode(0o700)).map_err(|_| err("profile_write_failed"))?;
        let dest = trash.join(format!("{id}-{tag}"));
        if fs::rename(&source, &dest).is_err() {
            for (from, to) in moved.iter().rev() {
                let _ = fs::rename(to, from);
            }
            return Err(err("profile_write_failed"));
        }
        moved.push((source, dest));
    }
    Ok(json!({"recoverable":true}))
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn display_names_do_not_move_identity() {
        let d = tempfile::tempdir().unwrap();
        let r = d.path().to_str().unwrap();
        let mut v = json!({"roots":{"data":r},"op":"profiles.rename","id":"test","name":"School"});
        fs::create_dir_all(d.path().join("Kyo/Profiles/test")).unwrap();
        run(&v).unwrap();
        v["op"] = json!("profiles.list");
        assert_eq!(run(&v).unwrap()["entries"][0]["name"], "School");
        v["op"] = json!("profiles.rename");
        v["id"] = json!("../test");
        assert!(run(&v).is_err());
    }
    #[test]
    fn removal_rejects_active_profile_and_preserves_recovery_data() {
        let d = tempfile::tempdir().unwrap();
        let roots: serde_json::Map<String, Value> = ["data", "config", "cache", "runtime"]
            .iter()
            .map(|k| (k.to_string(), json!(d.path().join(k))))
            .collect();
        for key in ["data", "config", "cache", "runtime"] {
            let path = std::path::PathBuf::from(roots[key].as_str().unwrap()).join("Kyo/Profiles/test");
            fs::create_dir_all(&path).unwrap();
            fs::write(path.join("fixture"), b"keep").unwrap();
        }
        let data = std::path::PathBuf::from(roots["data"].as_str().unwrap()).join("Kyo/Profiles/test");
        let mut request = json!({"roots":roots,"op":"profiles.delete","id":"test","active_data":data});
        assert_eq!(run(&request).unwrap_err(), "profile_in_use");
        assert!(data.exists());
        request["active_data"] = json!(d.path().join("another-profile"));
        assert_eq!(run(&request).unwrap()["recoverable"], true);
        assert!(!data.exists());
        let recovery = d.path().join("data/Kyo/DeletedProfiles");
        let restored = fs::read_dir(recovery).unwrap().next().unwrap().unwrap().path();
        assert_eq!(fs::read(restored.join("fixture")).unwrap(), b"keep");
    }
}
