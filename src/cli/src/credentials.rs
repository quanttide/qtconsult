//! 令牌：身份云命令行把登录状态写在共享凭据文件里，这里只按身份云地址取。
//!
//! 与 `qtcloud-consult` 命令行共用同一份文件：`QTCLOUD_CREDENTIALS` 优先，
//! 默认 `~/.config/quanttide/credentials.json`。

use std::path::PathBuf;

/// 凭据文件路径。
pub fn path() -> PathBuf {
    match std::env::var("QTCLOUD_CREDENTIALS") {
        Ok(custom) if !custom.is_empty() => PathBuf::from(custom),
        _ => {
            let home = std::env::var("HOME").unwrap_or_else(|_| ".".to_string());
            PathBuf::from(home).join(".config/quanttide/credentials.json")
        }
    }
}

/// 从凭据文本里取身份云地址对应的令牌。
pub fn token_from_text(text: &str, issuer: &str) -> Option<String> {
    let entries: serde_json::Value = serde_json::from_str(text).ok()?;
    entries
        .get(issuer)
        .and_then(|entry| entry.get("token"))
        .and_then(|token| token.as_str())
        .map(String::from)
}

/// 取令牌：文件读不到或没有对应身份云地址时，把路径与原因说清楚。
pub fn token(issuer: &str) -> Result<String, String> {
    let path = path();
    let text =
        std::fs::read_to_string(&path).map_err(|err| format!("{}：{}", path.display(), err))?;
    token_from_text(&text, issuer)
        .ok_or_else(|| format!("{}：没有 {} 的令牌，先登录身份云", path.display(), issuer))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn takes_token_by_issuer() {
        let text = r#"{"https://api.example.com/qtcloud-auth":{"token":"qtpat_abc"}}"#;
        assert_eq!(
            token_from_text(text, "https://api.example.com/qtcloud-auth"),
            Some("qtpat_abc".to_string())
        );
    }

    #[test]
    fn other_issuer_is_none() {
        let text = r#"{"https://other/qtcloud-auth":{"token":"x"}}"#;
        assert_eq!(
            token_from_text(text, "https://api.example.com/qtcloud-auth"),
            None
        );
    }

    #[test]
    fn broken_json_is_none() {
        assert_eq!(token_from_text("{", "issuer"), None);
    }
}
