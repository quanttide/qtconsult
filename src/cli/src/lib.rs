//! qtconsult 命令行库：命令树与方案子命令的实现。
//!
//! 方案模型、存取契约、定位与错误语义来自标准库 `quanttide-consult`；
//! HTTP 仓储来自 `qtcloud-consult` 的库。四个转换命令（requirement / research /
//! decision / execution）是 qtconsult 自有能力，留在二进制入口。

use std::fmt;
use std::path::{Path, PathBuf};
use std::time::Duration;

use clap::{Parser, Subcommand};
use qtcloud_consult::{DEFAULT_PROVIDER_URL, HttpSolutionRepository};
use quanttide_consult::{
    ApplicationError, RepositoryError, Solution, SolutionRepository, Target, ValidationError,
    resolve,
};
use serde::Deserialize;

const DEFAULT_AUTH_URL: &str = "https://api.quanttide.com/qtcloud-auth";

/// 量潮咨询命令行工具。
#[derive(Parser)]
#[command(name = "qtconsult")]
pub struct Cli {
    /// 数据面地址（provider）
    #[arg(long, global = true, env = "QTCLOUD_CONSULT_PROVIDER_URL")]
    pub provider: Option<String>,

    /// 令牌所属的身份云地址，须与登录时用的地址一致
    #[arg(long, global = true, env = "QTCLOUD_CONSULT_AUTH_URL")]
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

/// solution 子树的命令定义：五动词，形状与标准库 API 参考一致。
#[derive(Subcommand)]
pub enum SolutionCommand {
    /// 列清单（读公开）
    List {
        /// 只看某个父方案下的子方案
        #[arg(long)]
        parent: Option<String>,
    },

    /// 看一条：id 或 name（读公开）
    Get { target: String },

    /// 新建：文件是一条方案的 JSON
    Create { file: PathBuf },

    /// 整条替换：文件就是替换后的完整方案
    Update { target: String, file: PathBuf },

    /// 删除：只删这一条
    Delete { target: String },
}

/// CLI 错误：应用层错误直接透传，文件读取与凭据获取由 CLI 自理。
#[derive(Debug)]
pub enum CliError {
    Application(ApplicationError),
    File { path: String, reason: String },
    Credentials { reason: String },
}

impl fmt::Display for CliError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Application(error) => write!(f, "{error}"),
            Self::File { path, reason } => write!(f, "读方案文件失败：{path}：{reason}"),
            Self::Credentials { reason } => write!(f, "{reason}"),
        }
    }
}

impl From<ApplicationError> for CliError {
    fn from(error: ApplicationError) -> Self {
        Self::Application(error)
    }
}

impl From<RepositoryError> for CliError {
    fn from(error: RepositoryError) -> Self {
        Self::Application(ApplicationError::from(error))
    }
}

/// 数据面地址：`--provider` / `QTCLOUD_CONSULT_PROVIDER_URL` 优先，默认与 qtcloud-consult 同一个生产网关。
pub fn provider_url(explicit: Option<&str>) -> String {
    explicit
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(DEFAULT_PROVIDER_URL)
        .trim_end_matches('/')
        .to_string()
}

/// 身份云地址：`--auth` / `QTCLOUD_CONSULT_AUTH_URL` 优先。
pub fn auth_url(explicit: Option<&str>) -> String {
    explicit
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(DEFAULT_AUTH_URL)
        .trim_end_matches('/')
        .to_string()
}

/// 执行 `solution` 子命令。
pub fn run_solution(
    command: &SolutionCommand,
    provider: Option<&str>,
    auth: Option<&str>,
) -> Result<(), CliError> {
    let base = provider_url(provider);
    let issuer = auth_url(auth);

    match command {
        SolutionCommand::List { parent } => {
            let repo = HttpSolutionRepository::new(&base, None);
            let mut list = repo.list(parent.as_deref())?;
            list.sort_by(|a, b| a.name.cmp(&b.name));
            if list.is_empty() {
                match parent {
                    Some(parent) => println!("没有 parent={parent} 的方案"),
                    None => println!("数据面上还没有方案"),
                }
                return Ok(());
            }
            println!("{}", render_list(&list, &base));
            Ok(())
        }
        SolutionCommand::Get { target } => {
            let repo = HttpSolutionRepository::new(&base, None);
            let sol = resolve(&repo, &Target::parse(target))?;
            println!("{}", render_solution(&sol));
            Ok(())
        }
        SolutionCommand::Create { file } => {
            let sol = read_solution(file)?;
            validate_new(&sol)?;
            let repo = authed(&base, &issuer)?;
            let created = repo.create(&sol)?;
            println!("{}", render_receipt("create", &created));
            Ok(())
        }
        SolutionCommand::Update { target, file } => {
            let sol = read_solution(file)?;
            let repo = authed(&base, &issuer)?;
            let existing = resolve(&repo, &Target::parse(target))?;
            let sol = with_target_id(sol, &existing)?;
            let updated = repo.update(&existing.id, &sol)?;
            println!("{}", render_receipt("update", &updated));
            Ok(())
        }
        SolutionCommand::Delete { target } => {
            let repo = authed(&base, &issuer)?;
            let existing = resolve(&repo, &Target::parse(target))?;
            repo.delete(&existing.id)?;
            println!("{}", render_receipt("delete", &existing));
            Ok(())
        }
    }
}

/// 写操作的仓储：令牌从环境变量或身份云口令模式取，取不到直接报错。
fn authed(base: &str, issuer: &str) -> Result<HttpSolutionRepository, CliError> {
    let token = access_token(issuer)?;
    Ok(HttpSolutionRepository::new(base, Some(token)))
}

fn env_var(key: &str) -> Option<String> {
    std::env::var(key)
        .ok()
        .map(|value| value.trim().to_string())
        .filter(|value| !value.is_empty())
}

/// 凭据换 token：优先现成的 QTCONSULT_TOKEN，否则走身份云口令模式。
fn access_token(issuer: &str) -> Result<String, CliError> {
    if let Some(token) = env_var("QTCONSULT_TOKEN") {
        return Ok(token);
    }
    let username = env_var("QTCONSULT_USERNAME").ok_or_else(|| CliError::Credentials {
        reason:
            "写方案要登录：设置 QTCONSULT_USERNAME 与 QTCONSULT_PASSWORD，或直接给 QTCONSULT_TOKEN"
                .to_string(),
    })?;
    let password = env_var("QTCONSULT_PASSWORD").ok_or_else(|| CliError::Credentials {
        reason: "QTCONSULT_PASSWORD 未设置".to_string(),
    })?;
    let url = format!("{issuer}/oauth/token");
    let resp = ureq::post(&url)
        .timeout(Duration::from_secs(30))
        .set("Content-Type", "application/x-www-form-urlencoded")
        .send_form(&[
            ("grant_type", "password"),
            ("username", &username),
            ("password", &password),
        ])
        .map_err(|err| CliError::Credentials {
            reason: http_error("登录", err),
        })?;
    let body = resp.into_string().map_err(|err| CliError::Credentials {
        reason: format!("读取登录响应失败：{err}"),
    })?;
    serde_json::from_str::<serde_json::Value>(&body)
        .ok()
        .and_then(|value| {
            value
                .get("access_token")
                .and_then(|token| token.as_str())
                .map(String::from)
        })
        .ok_or_else(|| CliError::Credentials {
            reason: format!("登录返回里没有 access_token：{body}"),
        })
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

/// 文件里的报文形状：标准库 `serde` feature 落地后整段删。
#[derive(Debug, Deserialize)]
struct SolutionFile {
    #[serde(default)]
    id: String,
    #[serde(default)]
    name: String,
    #[serde(default)]
    parent: Option<String>,
    #[serde(default)]
    title: String,
    #[serde(default)]
    description: String,
    #[serde(default)]
    content: String,
}

impl From<SolutionFile> for Solution {
    fn from(file: SolutionFile) -> Self {
        let solution = Solution::new(
            file.id,
            file.name,
            file.title,
            file.description,
            file.content,
        );
        match file.parent.filter(|parent| !parent.is_empty()) {
            Some(parent) => solution.with_parent(parent),
            None => solution,
        }
    }
}

/// 读一份方案文件。文件不合法要说清是路径问题还是格式问题。
fn read_solution(path: &Path) -> Result<Solution, CliError> {
    let display = path.display().to_string();
    let raw = std::fs::read_to_string(path).map_err(|err| CliError::File {
        path: display.clone(),
        reason: err.to_string(),
    })?;
    let file: SolutionFile = serde_json::from_str(&raw).map_err(|err| CliError::File {
        path: display,
        reason: err.to_string(),
    })?;
    Ok(Solution::from(file))
}

/// 新建前校验：无 id 的输入由服务端生成 id，先把 id 补成合法 UUID 再走同一套领域校验。
fn validate_new(solution: &Solution) -> Result<(), CliError> {
    if solution.id.is_empty() {
        let mut probe = solution.clone();
        probe.id = "00000000-0000-4000-8000-000000000000".to_string();
        probe.validate().map_err(validation_error)
    } else {
        solution.validate().map_err(validation_error)
    }
}

/// 替换前按目标 id 对齐：文件 id 与目标一致才更新，不一致回校验错，缺 id 补目标 id。
fn with_target_id(mut solution: Solution, existing: &Solution) -> Result<Solution, CliError> {
    if !solution.id.is_empty() && solution.id != existing.id {
        return Err(validation_error(ValidationError(
            "文件里的 id 与目标不一致",
        )));
    }
    solution.id = existing.id.clone();
    solution.validate().map_err(validation_error)?;
    Ok(solution)
}

fn validation_error(error: ValidationError) -> CliError {
    CliError::Application(ApplicationError::Validation(error))
}

fn render_list(solutions: &[Solution], source: &str) -> String {
    let mut out = format!("{} 条方案（{}）", solutions.len(), source);
    for solution in solutions {
        match &solution.parent {
            Some(parent) => out.push_str(&format!(
                "\n  {} — {}（子方案，父：{}）",
                solution.name, solution.title, parent
            )),
            None => out.push_str(&format!("\n  {} — {}", solution.name, solution.title)),
        }
    }
    out
}

fn render_solution(solution: &Solution) -> String {
    let mut out = format!(
        "id:          {}\nname:        {}",
        solution.id, solution.name
    );
    if let Some(parent) = &solution.parent {
        out.push_str(&format!("\nparent:      {parent}"));
    }
    out.push_str(&format!(
        "\ntitle:       {}\ndescription: {}\n\n{}",
        solution.title, solution.description, solution.content
    ));
    out
}

fn render_receipt(action: &str, solution: &Solution) -> String {
    let verb = match action {
        "create" => "已新建",
        "update" => "已替换",
        "delete" => "已删除",
        other => other,
    };
    format!("{verb} {}（{}）", solution.name, solution.id)
}

#[cfg(test)]
mod tests {
    use super::*;

    const ID: &str = "6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e8f";

    #[test]
    fn renders_list_with_parent_marker() {
        let solutions = vec![
            Solution::new(ID, "devops-engineering", "工程交付", "", "## 方案\n"),
            Solution::new(ID, "devops-engineering-delivery", "交付", "", "## 方案\n")
                .with_parent("devops-engineering"),
        ];

        let out = render_list(&solutions, "https://api.quanttide.com/qtcloud-consult");
        assert!(out.contains("2 条方案（https://api.quanttide.com/qtcloud-consult）"));
        assert!(out.contains("  devops-engineering — 工程交付"));
        assert!(
            out.contains("  devops-engineering-delivery — 交付（子方案，父：devops-engineering）")
        );
    }

    #[test]
    fn renders_solution_block_and_receipt() {
        let solution = Solution::new(ID, "vibe-coding", "AI 编程", "摘要", "## 方案\n");
        let out = render_solution(&solution);
        assert!(out.contains(&format!("id:          {ID}")));
        assert!(out.contains("name:        vibe-coding"));
        assert!(!out.contains("parent:"));
        assert!(out.ends_with("## 方案\n"));
        assert_eq!(
            render_receipt("create", &solution),
            format!("已新建 vibe-coding（{ID}）")
        );
    }

    #[test]
    fn update_requires_matching_ids_and_fills_missing_id() {
        let existing = Solution::new(ID, "vibe-coding", "AI 编程", "摘要", "## 方案\n");

        let mut other = existing.clone();
        other.id = "857b440a-6949-40b3-955c-c9ded90be30c".to_string();
        assert!(with_target_id(other, &existing).is_err());

        let mut missing = existing.clone();
        missing.id = String::new();
        let aligned = with_target_id(missing, &existing).unwrap();
        assert_eq!(aligned.id, ID);
    }

    #[test]
    fn create_allows_missing_id_and_checks_domain_rules() {
        let mut solution = Solution::new("", "vibe-coding", "AI 编程", "摘要", "## 方案\n");
        assert!(validate_new(&solution).is_ok());

        solution.title = String::new();
        assert!(validate_new(&solution).is_err());
    }

    #[test]
    fn provider_and_auth_default_to_production_endpoints() {
        assert_eq!(
            provider_url(None),
            "https://api.quanttide.com/qtcloud-consult"
        );
        assert_eq!(auth_url(None), "https://api.quanttide.com/qtcloud-auth");
        assert_eq!(
            provider_url(Some("http://localhost:8080/")),
            "http://localhost:8080"
        );
    }
}
