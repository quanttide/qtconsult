use clap::{Parser, Subcommand};
use quanttide_agent::llm::{CompleteOptions, LLM};
use quanttide_agent::message::Message;
use std::path::{Path, PathBuf};
use std::time::Duration;
use std::{env, fs};

#[derive(Parser)]
#[command(name = "qtconsult")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Parser)]
enum Commands {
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
    /// 方案契约维护：对接 provider 的 /solutions 接口
    Solution {
        #[command(subcommand)]
        action: SolutionCommands,
    },
}

#[derive(Subcommand)]
enum SolutionCommands {
    /// 列出全部方案契约（匿名可读）
    List,
    /// 取单个方案契约（匿名可读）
    Get {
        /// 方案 name：存储键、方案站地址与认领关联键
        name: String,
    },
    /// 整体写入一个方案契约（不合并，需登录凭据）
    Update {
        name: String,
        /// 契约 JSON 文件
        #[arg(short, long)]
        file: PathBuf,
    },
    /// 删除一个方案契约（需登录凭据）
    Delete {
        /// 方案 name
        name: String,
    },
}

fn run_llm(md: &str, fmt: &str) -> Result<String, String> {
    let api_key =
        env::var("DEEPSEEK_API_KEY").map_err(|_| "DEEPSEEK_API_KEY 未设置".to_string())?;
    let llm = LLM::new("deepseek-v4-flash", "https://api.deepseek.com", &api_key);
    let msg = Message::new(
        "user",
        &format!("将以下Markdown解析为{fmt}结构，只输出：\n{md}"),
    );
    let opts = CompleteOptions {
        temperature: Some(0.1),
        ..Default::default()
    };
    llm.complete(&[msg], opts)
        .map(|r| r.content)
        .map_err(|e| format!("llm: {e}"))
}

fn md_to_file(input: PathBuf, output: PathBuf, fmt: &str) -> Result<(), String> {
    let md = fs::read_to_string(&input).map_err(|e| format!("read: {e}"))?;
    let content = run_llm(&md, fmt)?;
    fs::create_dir_all(output.parent().unwrap_or(&output)).map_err(|e| format!("mkdir: {e}"))?;
    fs::write(&output, &content).map_err(|e| format!("write: {e}"))?;
    println!("{}", content);
    Ok(())
}

// ---------- 方案契约：对接 provider /solutions ----------

const DEFAULT_API_BASE: &str = "https://api.quanttide.com/qtconsult";

/// 读环境变量，空串与未设同义（与 provider 的 getEnv 同口径）。
fn env_var(key: &str) -> Option<String> {
    env::var(key)
        .ok()
        .map(|v| v.trim().to_string())
        .filter(|v| !v.is_empty())
}

/// provider 网关基址（含 /qtconsult，与 API 参考的基址一致），去掉尾部斜杠。
fn api_base() -> String {
    env_var("QTCONSULT_API_BASE_URL")
        .unwrap_or_else(|| DEFAULT_API_BASE.to_string())
        .trim_end_matches('/')
        .to_string()
}

/// 身份云基址：显式配置优先，否则取 API 基址的源加 /qtcloud-auth（与 Studio 同一口径）。
fn auth_base() -> String {
    match env_var("QTCONSULT_AUTH_BASE_URL") {
        Some(v) => v,
        None => format!("{}/qtcloud-auth", origin_of(&api_base())),
    }
}

/// URL 的源：到第三个斜杠为止，`https://host/path` → `https://host`。
fn origin_of(base: &str) -> String {
    base.split('/').take(3).collect::<Vec<_>>().join("/")
}

/// 把 HTTP 失败翻成一句人话：服务端的 error.message 优先，网关空响应体只报状态码。
fn http_error(op: &str, err: ureq::Error) -> String {
    match err {
        ureq::Error::Status(code, resp) => {
            let body = resp.into_string().unwrap_or_default();
            let detail = serde_json::from_str::<serde_json::Value>(&body)
                .ok()
                .and_then(|v| {
                    v.pointer("/error/message")
                        .and_then(|m| m.as_str())
                        .map(String::from)
                })
                .unwrap_or_default();
            if detail.is_empty() {
                format!("{op} 失败：HTTP {code}")
            } else {
                format!("{op} 失败：HTTP {code} {detail}")
            }
        }
        ureq::Error::Transport(t) => format!("{op} 失败：{t}"),
    }
}

fn get(path: &str) -> Result<String, String> {
    let url = format!("{}{path}", api_base());
    let resp = ureq::get(&url)
        .timeout(Duration::from_secs(30))
        .call()
        .map_err(|e| http_error(&format!("GET {path}"), e))?;
    resp.into_string().map_err(|e| format!("读取响应失败：{e}"))
}

/// 凭据换 token：优先现成的 QTCONSULT_TOKEN，否则走身份云口令模式（与 Studio 登录同一条路）。
fn access_token() -> Result<String, String> {
    if let Some(t) = env_var("QTCONSULT_TOKEN") {
        return Ok(t);
    }
    let username = env_var("QTCONSULT_USERNAME").ok_or_else(|| {
        "写契约要登录：设置 QTCONSULT_USERNAME 与 QTCONSULT_PASSWORD，或直接给 QTCONSULT_TOKEN"
            .to_string()
    })?;
    let password =
        env_var("QTCONSULT_PASSWORD").ok_or_else(|| "QTCONSULT_PASSWORD 未设置".to_string())?;
    let url = format!("{}/oauth/token", auth_base());
    let resp = ureq::post(&url)
        .timeout(Duration::from_secs(30))
        .set("Content-Type", "application/x-www-form-urlencoded")
        .send_form(&[
            ("grant_type", "password"),
            ("username", &username),
            ("password", &password),
        ])
        .map_err(|e| http_error("登录", e))?;
    let body = resp
        .into_string()
        .map_err(|e| format!("读取登录响应失败：{e}"))?;
    serde_json::from_str::<serde_json::Value>(&body)
        .ok()
        .and_then(|v| {
            v.get("access_token")
                .and_then(|t| t.as_str())
                .map(String::from)
        })
        .ok_or_else(|| format!("登录返回里没有 access_token：{body}"))
}

/// PUT /solutions/{name}：整体覆盖，不合并；字段与 name 一致性由服务端校验，CLI 原样转印错误。
fn update_solution(name: &str, file: &Path) -> Result<(), String> {
    let body = fs::read_to_string(file).map_err(|e| format!("read: {e}"))?;
    let token = access_token()?;
    let path = format!("/solutions/{name}");
    let url = format!("{}{path}", api_base());
    let resp = ureq::put(&url)
        .timeout(Duration::from_secs(30))
        .set("Authorization", &format!("Bearer {token}"))
        .set("Content-Type", "application/json")
        .send_string(&body)
        .map_err(|e| http_error("写入方案", e))?;
    let out = resp
        .into_string()
        .map_err(|e| format!("读取响应失败：{e}"))?;
    println!("{out}");
    Ok(())
}

/// DELETE /solutions/{name}：只删契约对象，认领与反馈记录不动；
/// fixtures 里的样例方案冷启动会被种子补回，正式删要重打代码包。
fn delete_solution(name: &str) -> Result<(), String> {
    let token = access_token()?;
    let path = format!("/solutions/{name}");
    let url = format!("{}{path}", api_base());
    let resp = ureq::delete(&url)
        .timeout(Duration::from_secs(30))
        .set("Authorization", &format!("Bearer {token}"))
        .call()
        .map_err(|e| http_error("删除方案", e))?;
    let out = resp
        .into_string()
        .map_err(|e| format!("读取响应失败：{e}"))?;
    println!("{out}");
    Ok(())
}

fn main() -> Result<(), String> {
    match Cli::parse().command {
        Commands::Requirement { input, output } => md_to_file(
            input,
            output,
            "JSON requirement 字段：客户诉求、现状、确认状态",
        ),
        Commands::Research { input, output } => md_to_file(
            input,
            output,
            "JSON research 字段：调研发现、领域归属、因果与依赖",
        ),
        Commands::Decision { input, output } => md_to_file(
            input,
            output,
            "JSON decision 字段：候选方案、对比维度、客户倾向、沟通记录",
        ),
        Commands::Execution { input, output } => md_to_file(
            input,
            output,
            "JSON execution 字段：任务、责任人、进度、阻塞",
        ),
        Commands::Solution { action } => match action {
            SolutionCommands::List => get("/solutions").map(|out| println!("{out}")),
            SolutionCommands::Get { name } => {
                get(&format!("/solutions/{name}")).map(|out| println!("{out}"))
            }
            SolutionCommands::Update { name, file } => update_solution(&name, &file),
            SolutionCommands::Delete { name } => delete_solution(&name),
        },
    }
}

#[cfg(test)]
mod tests {
    use super::origin_of;

    #[test]
    fn origin_of_keeps_scheme_and_host_only() {
        assert_eq!(
            origin_of("https://api.quanttide.com/qtconsult"),
            "https://api.quanttide.com"
        );
    }

    #[test]
    fn origin_of_local_base_without_path() {
        assert_eq!(origin_of("http://127.0.0.1:8080"), "http://127.0.0.1:8080");
    }
}
