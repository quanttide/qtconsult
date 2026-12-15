//! qtconsult 命令行库：命令树与方案子命令入口。
//!
//! 方案命令形状、执行、排版与错误语义都来自标准库 `quanttide-consult` 的 `cli`
//! feature；HTTP 仓储也来自标准库的 `http` feature。应用只留全局参数、凭据与四个
//! 转换命令（requirement / research / decision / execution）。

mod credentials;

use std::path::PathBuf;
use std::process::ExitCode;
use std::time::Duration;

use clap::{Parser, Subcommand};
use quanttide_consult::http::HttpSolutionRepository;

pub use quanttide_consult::cli::SolutionCommand;

/// 自己的 provider：qtconsult 后端默认走这里，不借其他产品的数据面。
const DEFAULT_PROVIDER_URL: &str = "https://api.quanttide.com/qtconsult";

const DEFAULT_AUTH_URL: &str = "https://api.quanttide.com/qtcloud-auth";

/// 量潮咨询命令行工具。
#[derive(Parser)]
#[command(name = "qtconsult")]
pub struct Cli {
    /// 数据面地址（provider）
    #[arg(long, global = true, env = "QTCONSULT_PROVIDER_URL")]
    pub provider: Option<String>,

    /// 令牌所属的身份云地址，须与登录时用的地址一致
    #[arg(long, global = true, env = "QTCONSULT_AUTH_URL")]
    pub auth: Option<String>,

    #[command(subcommand)]
    pub command: Commands,
}

/// 顶层子命令：四阶段转换 + `solution`。
#[derive(Subcommand)]
pub enum Commands {
    Requirement {
        #[arg(short, long)]
        input: PathBuf,
        #[arg(short, long)]
        output: PathBuf,
    },
    Research {
        #[arg(short, long)]
        input: PathBuf,
        #[arg(short, long)]
        output: PathBuf,
    },
    Decision {
        #[arg(short, long)]
        input: PathBuf,
        #[arg(short, long)]
        output: PathBuf,
    },
    Execution {
        #[arg(short, long)]
        input: PathBuf,
        #[arg(short, long)]
        output: PathBuf,
    },
    /// 方案：列清单、看一条、新建、整条替换、删除
    Solution {
        #[command(subcommand)]
        command: SolutionCommand,
    },
}

/// 数据面地址：`--provider` / `QTCONSULT_PROVIDER_URL` 优先，默认自己的 provider。
pub fn provider_url(explicit: Option<&str>) -> String {
    explicit
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(DEFAULT_PROVIDER_URL)
        .trim_end_matches('/')
        .to_string()
}

/// 身份云地址：`--auth` / `QTCONSULT_AUTH_URL` 优先。
pub fn auth_url(explicit: Option<&str>) -> String {
    explicit
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(DEFAULT_AUTH_URL)
        .trim_end_matches('/')
        .to_string()
}

/// 执行 `solution` 子命令：写操作先取令牌，再把仓储交给标准库入口。
pub fn run_solution(
    command: &SolutionCommand,
    provider: Option<&str>,
    auth: Option<&str>,
) -> ExitCode {
    let base = provider_url(provider);
    let issuer = auth_url(auth);
    let token = if matches!(
        command,
        SolutionCommand::Create { .. }
            | SolutionCommand::Update { .. }
            | SolutionCommand::Delete { .. }
    ) {
        match access_token(&issuer) {
            Ok(token) => Some(token),
            Err(reason) => {
                eprintln!("{reason}");
                return ExitCode::FAILURE;
            }
        }
    } else {
        None
    };
    let repository = HttpSolutionRepository::new(&base, token);
    quanttide_consult::cli::execute(command, &repository, &base)
}

fn env_var(key: &str) -> Option<String> {
    std::env::var(key)
        .ok()
        .map(|value| value.trim().to_string())
        .filter(|value| !value.is_empty())
}

/// 凭据换 token：优先现成的 QTCONSULT_TOKEN，否则读身份云的共享登录凭据，再退回口令模式。
fn access_token(issuer: &str) -> Result<String, String> {
    if let Some(token) = env_var("QTCONSULT_TOKEN") {
        return Ok(token);
    }
    let credentials_error = match credentials::token(issuer) {
        Ok(token) => return Ok(token),
        Err(reason) => reason,
    };
    let username = env_var("QTCONSULT_USERNAME").ok_or_else(|| {
        format!(
            "写方案要登录：{credentials_error}；或设置 QTCONSULT_TOKEN，或设置 QTCONSULT_USERNAME 与 QTCONSULT_PASSWORD"
        )
    })?;
    let password =
        env_var("QTCONSULT_PASSWORD").ok_or_else(|| "QTCONSULT_PASSWORD 未设置".to_string())?;
    let url = format!("{issuer}/oauth/token");
    let resp = ureq::post(&url)
        .timeout(Duration::from_secs(30))
        .set("Content-Type", "application/x-www-form-urlencoded")
        .send_form(&[
            ("grant_type", "password"),
            ("username", &username),
            ("password", &password),
        ])
        .map_err(|err| http_error("登录", err))?;
    let body = resp
        .into_string()
        .map_err(|err| format!("读取登录响应失败：{err}"))?;
    serde_json::from_str::<serde_json::Value>(&body)
        .ok()
        .and_then(|value| {
            value
                .get("access_token")
                .and_then(|token| token.as_str())
                .map(String::from)
        })
        .ok_or_else(|| format!("登录返回里没有 access_token：{body}"))
}

/// 把 HTTP 失败翻成一句人话：服务端的 error.message 优先，网关空响应体只报状态码。
fn http_error(op: &str, err: ureq::Error) -> String {
    match err {
        ureq::Error::Status(code, resp) => {
            let body = resp.into_string().unwrap_or_default();
            let detail = serde_json::from_str::<serde_json::Value>(&body)
                .ok()
                .and_then(|value| {
                    value
                        .pointer("/error/message")
                        .and_then(|message| message.as_str())
                        .map(String::from)
                })
                .unwrap_or_default();
            if detail.is_empty() {
                format!("{op} 失败：HTTP {code}")
            } else {
                format!("{op} 失败：HTTP {code} {detail}")
            }
        }
        ureq::Error::Transport(transport) => format!("{op} 失败：{transport}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn provider_and_auth_default_to_production_endpoints() {
        assert_eq!(
            provider_url(None),
            "https://api.quanttide.com/qtconsult"
        );
        assert_eq!(auth_url(None), "https://api.quanttide.com/qtcloud-auth");
        assert_eq!(
            provider_url(Some("http://localhost:8080/")),
            "http://localhost:8080"
        );
    }
}
