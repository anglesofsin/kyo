mod profiles;
use secret_service::{EncryptionType, blocking::SecretService};
use serde_json::{Value, json};
use std::{
    collections::HashMap,
    fs::{self, OpenOptions},
    io::{self, Read, Write},
    os::unix::fs::{OpenOptionsExt, PermissionsExt},
    path::Path,
};
fn err(code: &str) -> String {
    code.to_owned()
}
fn field<'a>(v: &'a Value, k: &str) -> Result<&'a str, String> {
    v[k].as_str().ok_or_else(|| err("invalid_request"))
}
fn identifier(s: &str) -> bool {
    !s.is_empty() && s.len() <= 128 && s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}
fn origin(s: &str) -> Result<String, String> {
    let u = url::Url::parse(s).map_err(|_| err("invalid_origin"))?;
    if !["https", "http"].contains(&u.scheme())
        || u.host_str().is_none()
        || !u.username().is_empty()
        || u.password().is_some()
        || u.query().is_some()
        || u.fragment().is_some()
        || u.path() != "/"
    {
        return Err(err("invalid_origin"));
    }
    Ok(u.origin().ascii_serialization())
}
fn run(v: &Value, root: &Path) -> Result<Value, String> {
    let profile = field(v, "profile")?;
    if !identifier(profile) {
        return Err(err("invalid_profile"));
    }
    let op = field(v, "op")?;
    if v["private"].as_bool().ok_or_else(|| err("invalid_request"))? {
        return Err(err("private_mode"));
    }
    if op.starts_with("profiles.") {
        return profiles::run(v);
    }
    if op.starts_with("credentials.") {
        let o = if op == "credentials.unlock" {
            String::new()
        } else {
            origin(field(v, "origin")?)?
        };
        let ss = SecretService::connect(EncryptionType::Dh).map_err(|_| err("keyring_unavailable"))?;
        let c = ss.get_default_collection().map_err(|_| err("keyring_missing"))?;
        if op == "credentials.unlock" {
            c.unlock().map_err(|_| err("keyring_locked"))?;
            return Ok(json!({}));
        }
        if c.is_locked().map_err(|_| err("keyring_unavailable"))? {
            return Err(err("keyring_locked"));
        }
        let mut attrs = HashMap::from([
            ("application", "org.kyo.vault.v1"),
            ("profile", profile),
            ("origin", o.as_str()),
        ]);
        if op != "credentials.list" {
            let user = field(v, "username")?;
            if user.len() > 1024 || user.contains('\0') {
                return Err(err("invalid_username"));
            }
            attrs.insert("username", user);
        }
        let items = c.search_items(attrs.clone()).map_err(|_| err("keyring_unavailable"))?;
        if op == "credentials.list" {
            let mut entries = vec![];
            for i in items {
                let a = i.get_attributes().map_err(|_| err("keyring_unavailable"))?;
                entries.push(json!({"origin":o,"username":a.get("username")}));
            }
            return Ok(json!({"entries":entries}));
        }
        for i in &items {
            if i.is_locked().map_err(|_| err("keyring_unavailable"))? {
                return Err(err("keyring_locked"));
            }
        }
        match op {
            "credentials.put" => {
                let p = field(v, "password")?;
                if p.is_empty() || p.len() > 16384 {
                    return Err(err("invalid_password"));
                }
                c.create_item("Kyo credential", attrs, p.as_bytes(), true, "text/plain")
                    .map_err(|_| err("keyring_write_failed"))?;
                Ok(json!({}))
            }
            "credentials.reveal" => {
                let i = items.first().ok_or_else(|| err("not_found"))?;
                let p = i.get_secret().map_err(|_| err("keyring_locked"))?;
                let s = String::from_utf8(p).map_err(|_| err("invalid_secret"))?;
                Ok(json!({"value":{"password":s}}))
            }
            "credentials.delete" => {
                for i in items {
                    i.delete().map_err(|_| err("keyring_write_failed"))?;
                }
                Ok(json!({}))
            }
            _ => Err(err("unknown_operation")),
        }
    } else if op.starts_with("addresses.") {
        if fs::symlink_metadata(root).is_ok_and(|m| m.file_type().is_symlink()) {
            return Err(err("unsafe_storage"));
        }
        fs::create_dir_all(root).map_err(|_| err("storage_unavailable"))?;
        fs::set_permissions(root, fs::Permissions::from_mode(0o700)).map_err(|_| err("storage_unavailable"))?;
        let path = root.join(format!("addresses-{profile}.json"));
        if fs::symlink_metadata(&path).is_ok_and(|m| m.file_type().is_symlink() || m.len() > 1024 * 1024) {
            return Err(err("unsafe_storage"));
        }
        let mut entries: Vec<Value> = match fs::read(&path) {
            Ok(b) => serde_json::from_slice(&b).map_err(|_| err("storage_corrupt"))?,
            Err(e) if e.kind() == io::ErrorKind::NotFound => vec![],
            Err(_) => return Err(err("storage_unavailable")),
        };
        if op == "addresses.list" {
            return Ok(json!({"entries":entries}));
        }
        let a = &v["address"];
        let id = field(a, "id")?;
        if !identifier(id) {
            return Err(err("invalid_address"));
        }
        if op == "addresses.put" {
            let mut clean = serde_json::Map::new();
            for k in [
                "id",
                "name",
                "line1",
                "line2",
                "city",
                "region",
                "postal_code",
                "country",
                "phone",
                "email",
            ] {
                let s = a[k].as_str().unwrap_or("");
                if s.len() > 2048 || s.contains('\0') {
                    return Err(err("invalid_address"));
                }
                clean.insert(k.into(), json!(s));
            }
            entries.retain(|e| e["id"] != id);
            entries.push(Value::Object(clean));
        } else if op == "addresses.delete" {
            entries.retain(|e| e["id"] != id)
        } else {
            return Err(err("unknown_operation"));
        }
        let tmp = root.join(format!(".addresses-{profile}-{}.tmp", std::process::id()));
        let result = (|| {
            let mut f = OpenOptions::new().write(true).create_new(true).mode(0o600).open(&tmp)?;
            f.write_all(&serde_json::to_vec(&entries)?)?;
            f.sync_all()?;
            fs::rename(&tmp, &path)?;
            fs::File::open(root)?.sync_all()
        })()
        .map_err(|_: io::Error| err("storage_write_failed"));
        if result.is_err() {
            let _ = fs::remove_file(tmp);
        }
        result?;
        Ok(json!({"entries":entries}))
    } else {
        Err(err("unknown_operation"))
    }
}
fn main() {
    let args: Vec<_> = std::env::args().collect();
    let mut input = String::new();
    let response = if args.len() != 3 || args[1] != "--data-dir" {
        Err(err("invalid_arguments"))
    } else if io::stdin().take(65537).read_to_string(&mut input).is_err() || input.len() > 65536 {
        Err(err("invalid_request"))
    } else {
        serde_json::from_str::<Value>(&input)
            .map_err(|_| err("invalid_request"))
            .and_then(|v| run(&v, Path::new(&args[2])))
    };
    let mut out = json!({"ok":true,"entries":[],"error":"","code":"","value":null});
    match response {
        Ok(Value::Object(m)) => {
            for (k, v) in m {
                out[k] = v;
            }
        }
        Ok(_) => {}
        Err(c) => {
            out["ok"] = json!(false);
            out["error"] = json!(c);
            out["code"] = json!(c);
        }
    }
    println!("{out}");
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn origins() {
        assert_eq!(origin("https://EXAMPLE.com:443").unwrap(), "https://example.com");
        for s in ["file:///tmp/a", "https://x/a", "https://u:p@x", "https://x?q=1"] {
            assert!(origin(s).is_err())
        }
        assert_ne!(origin("http://x").unwrap(), origin("https://x").unwrap());
    }
    #[test]
    fn profiles_and_private() {
        let d = tempfile::tempdir().unwrap();
        let a = json!({"profile":"a","private":false,"op":"addresses.put","address":{"id":"one","name":"A"}});
        run(&a, d.path()).unwrap();
        assert_eq!(
            run(&json!({"profile":"b","private":false,"op":"addresses.list"}), d.path()).unwrap()["entries"],
            json!([])
        );
        assert!(
            run(
                &json!({"profile":"../b","private":false,"op":"addresses.list"}),
                d.path()
            )
            .is_err()
        );
        assert!(
            run(
                &json!({"profile":"a","private":true,"op":"addresses.delete","address":{"id":"one"}}),
                d.path()
            )
            .is_err()
        );
        assert_eq!(
            fs::metadata(d.path().join("addresses-a.json"))
                .unwrap()
                .permissions()
                .mode()
                & 0o777,
            0o600
        );
    }
}
