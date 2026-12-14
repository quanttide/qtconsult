//! Adapter 契约测试：用本地桩 HTTP 服务跑真实 CLI 二进制，验证 HTTP 状态码映射、
//! 读写一致性、认证头与「校验不过不发请求」。

use std::collections::BTreeMap;
use std::io::{Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream};
use std::path::PathBuf;
use std::process::{Command, Output};
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};
use std::time::Duration;

const ID_ROOT: &str = "6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e8f";
const ID_VIBE: &str = "857b440a-6949-40b3-955c-c9ded90be30c";
const ID_CHILD: &str = "75439bbd-6949-40b3-955c-c9ded90be30c";
const ID_MISSING: &str = "11111111-1111-4111-8111-111111111111";
const ID_NEW: &str = "99999999-9999-4999-8999-999999999999";
const TOKEN: &str = "qtpat_test";

#[derive(Clone, Debug)]
struct RecordedRequest {
    method: String,
    target: String,
    headers: BTreeMap<String, String>,
    body: String,
}

struct StubServer {
    addr: SocketAddr,
    requests: Arc<Mutex<Vec<RecordedRequest>>>,
    stop: Arc<AtomicBool>,
    handle: Option<JoinHandle<()>>,
}

impl StubServer {
    fn start<F>(handler: F) -> Self
    where
        F: Fn(&RecordedRequest) -> (u16, &'static str, String) + Send + Sync + 'static,
    {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        listener.set_nonblocking(true).unwrap();

        let requests = Arc::new(Mutex::new(Vec::new()));
        let stop = Arc::new(AtomicBool::new(false));
        let handler = Arc::new(handler);

        let requests_for_thread = Arc::clone(&requests);
        let stop_for_thread = Arc::clone(&stop);
        let handle = thread::spawn(move || {
            while !stop_for_thread.load(Ordering::Relaxed) {
                match listener.accept() {
                    Ok((stream, _)) => {
                        let requests = Arc::clone(&requests_for_thread);
                        let handler = Arc::clone(&handler);
                        thread::spawn(move || {
                            handle_connection(stream, &requests, handler.as_ref());
                        });
                    }
                    Err(err) if err.kind() == std::io::ErrorKind::WouldBlock => {
                        thread::sleep(Duration::from_millis(5));
                    }
                    Err(_) => break,
                }
            }
        });

        Self {
            addr,
            requests,
            stop,
            handle: Some(handle),
        }
    }

    fn url(&self) -> String {
        format!("http://{}", self.addr)
    }

    fn requests(&self) -> Vec<RecordedRequest> {
        self.requests.lock().unwrap().clone()
    }

    fn count(&self, method: &str, target: &str) -> usize {
        self.requests()
            .iter()
            .filter(|req| req.method == method && req.target == target)
            .count()
    }
}

impl Drop for StubServer {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
        let _ = TcpStream::connect(self.addr);
        if let Some(handle) = self.handle.take() {
            let _ = handle.join();
        }
    }
}

fn handle_connection<F>(mut stream: TcpStream, requests: &Mutex<Vec<RecordedRequest>>, handler: &F)
where
    F: Fn(&RecordedRequest) -> (u16, &'static str, String),
{
    let Some(request) = read_request(&mut stream) else {
        return;
    };
    requests.lock().unwrap().push(request.clone());
    let (status, reason, body) = handler(&request);
    let response = format!(
        "HTTP/1.1 {status} {reason}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
        body.len()
    );
    let _ = stream.write_all(response.as_bytes());
    let _ = stream.flush();
}

fn read_request(stream: &mut TcpStream) -> Option<RecordedRequest> {
    let mut buffer = Vec::new();
    let mut chunk = [0u8; 1024];
    let header_end;

    loop {
        let n = stream.read(&mut chunk).ok()?;
        if n == 0 {
            return None;
        }
        buffer.extend_from_slice(&chunk[..n]);
        if let Some(pos) = find_subsequence(&buffer, b"\r\n\r\n") {
            header_end = pos + 4;
            break;
        }
    }

    let head = String::from_utf8_lossy(&buffer[..header_end - 4]).to_string();
    let mut lines = head.split("\r\n");
    let request_line = lines.next()?;
    let mut parts = request_line.split_whitespace();
    let method = parts.next()?.to_string();
    let target = parts.next()?.to_string();

    let mut headers = BTreeMap::new();
    for line in lines {
        if let Some((name, value)) = line.split_once(':') {
            headers.insert(name.trim().to_ascii_lowercase(), value.trim().to_string());
        }
    }

    let length: usize = headers
        .get("content-length")
        .and_then(|value| value.parse().ok())
        .unwrap_or(0);
    while buffer.len() < header_end + length {
        let n = stream.read(&mut chunk).ok()?;
        if n == 0 {
            break;
        }
        buffer.extend_from_slice(&chunk[..n]);
    }
    let end = (header_end + length).min(buffer.len());
    let body = String::from_utf8_lossy(&buffer[header_end..end]).to_string();

    Some(RecordedRequest {
        method,
        target,
        headers,
        body,
    })
}

fn find_subsequence(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    haystack
        .windows(needle.len())
        .position(|window| window == needle)
}

fn run_cli_at(base: &str, args: &[&str], envs: &[(&str, &str)]) -> Output {
    let mut cmd = Command::new(env!("CARGO_BIN_EXE_qtconsult"));
    cmd.arg("--provider").arg(base);
    cmd.args(args);
    for key in [
        "QTCLOUD_CONSULT_PROVIDER_URL",
        "QTCLOUD_CONSULT_AUTH_URL",
        "QTCONSULT_TOKEN",
        "QTCONSULT_USERNAME",
        "QTCONSULT_PASSWORD",
    ] {
        cmd.env_remove(key);
    }
    cmd.env(
        "QTCLOUD_CREDENTIALS",
        std::env::temp_dir().join("qtconsult-missing-credentials.json"),
    );
    for (key, value) in envs {
        cmd.env(key, value);
    }
    cmd.output().expect("运行 qtconsult 失败")
}

fn run_cli(server: &StubServer, args: &[&str], envs: &[(&str, &str)]) -> Output {
    run_cli_at(&server.url(), args, envs)
}

fn stdout(output: &Output) -> String {
    String::from_utf8_lossy(&output.stdout).to_string()
}

fn stderr(output: &Output) -> String {
    String::from_utf8_lossy(&output.stderr).to_string()
}

fn solution_json(id: &str, name: &str, parent: Option<&str>, title: &str) -> String {
    let parent = parent
        .map(|parent| format!(r#","parent":"{parent}""#))
        .unwrap_or_default();
    format!(
        r#"{{"id":"{id}","name":"{name}"{parent},"title":"{title}","description":"摘要","content":"正文"}}"#
    )
}

static FILE_SEQ: AtomicUsize = AtomicUsize::new(0);

fn write_file(content: &str) -> PathBuf {
    let seq = FILE_SEQ.fetch_add(1, Ordering::Relaxed);
    let path = std::env::temp_dir().join(format!(
        "qtconsult-adapter-{}-{seq}.json",
        std::process::id()
    ));
    std::fs::write(&path, content).unwrap();
    path
}

#[test]
fn read_commands_follow_adapter_contract() {
    let server = StubServer::start(|req| match (req.method.as_str(), req.target.as_str()) {
        ("GET", "/solutions") => (
            200,
            "OK",
            format!(
                "[{},{}]",
                solution_json(ID_VIBE, "vibe-coding", None, "AI 编程"),
                solution_json(ID_ROOT, "devops-engineering", None, "DevOps 工程")
            ),
        ),
        ("GET", "/solutions?parent=devops-engineering") => (
            200,
            "OK",
            format!(
                "[{}]",
                solution_json(
                    ID_CHILD,
                    "devops-engineering-delivery",
                    Some("devops-engineering"),
                    "交付"
                )
            ),
        ),
        ("GET", target) if target == format!("/solutions/{ID_ROOT}") => (
            200,
            "OK",
            solution_json(ID_ROOT, "devops-engineering", None, "DevOps 工程"),
        ),
        _ => (
            404,
            "Not Found",
            r#"{"error":{"code":"not_found","message":"方案不存在"}}"#.to_string(),
        ),
    });

    let output = run_cli(&server, &["solution", "list"], &[]);
    assert!(output.status.success());
    let text = stdout(&output);
    assert!(text.contains(&format!("2 条方案（{}）", server.url())));
    let devops = text.find("devops-engineering — DevOps 工程").unwrap();
    let vibe = text.find("vibe-coding — AI 编程").unwrap();
    assert!(devops < vibe, "清单应按 name 排：{text}");
    assert!(stderr(&output).is_empty());

    let output = run_cli(
        &server,
        &["solution", "list", "--parent", "devops-engineering"],
        &[],
    );
    assert!(output.status.success());
    let text = stdout(&output);
    assert!(
        text.contains("  devops-engineering-delivery — 交付（子方案，父：devops-engineering）")
    );

    let output = run_cli(&server, &["solution", "get", "devops-engineering"], &[]);
    assert!(output.status.success());
    let text = stdout(&output);
    assert!(text.contains(&format!("id:          {ID_ROOT}")));
    assert!(text.contains("name:        devops-engineering"));
    assert!(text.contains("title:       DevOps 工程"));
    assert!(text.contains("正文"));

    let output = run_cli(&server, &["solution", "get", ID_ROOT], &[]);
    assert!(output.status.success());
    assert!(stdout(&output).contains(&format!("id:          {ID_ROOT}")));

    let output = run_cli(&server, &["solution", "get", ID_MISSING], &[]);
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains(&format!("没有方案：{ID_MISSING}")));

    for request in server.requests() {
        assert!(
            !request.headers.contains_key("authorization"),
            "读请求不应携带令牌：{request:?}"
        );
    }
}

#[test]
fn ambiguous_name_is_reported_with_count() {
    let server = StubServer::start(|_| {
        (
            200,
            "OK",
            format!(
                "[{},{}]",
                solution_json(ID_ROOT, "vibe-coding", None, "第一份"),
                solution_json(ID_VIBE, "vibe-coding", None, "第二份")
            ),
        )
    });

    let output = run_cli(&server, &["solution", "get", "vibe-coding"], &[]);
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains("name「vibe-coding」对上 2 条方案，改用 id"));
}

#[test]
fn write_commands_use_token_and_validate_before_request() {
    let server = StubServer::start(|req| match (req.method.as_str(), req.target.as_str()) {
        ("GET", "/solutions") => (
            200,
            "OK",
            format!(
                "[{},{}]",
                solution_json(ID_ROOT, "devops-engineering", None, "DevOps 工程"),
                solution_json(ID_VIBE, "vibe-coding", None, "AI 编程")
            ),
        ),
        ("GET", target) if target == format!("/solutions/{ID_VIBE}") => (
            200,
            "OK",
            solution_json(ID_VIBE, "vibe-coding", None, "AI 编程"),
        ),
        ("POST", "/solutions") => (
            201,
            "Created",
            solution_json(ID_NEW, "vibe-coding-new", None, "新方案"),
        ),
        ("PUT", target) if target == format!("/solutions/{ID_ROOT}") => (
            200,
            "OK",
            solution_json(ID_ROOT, "devops-engineering", None, "更新后的工程"),
        ),
        ("PUT", target) if target == format!("/solutions/{ID_VIBE}") => (
            404,
            "Not Found",
            r#"{"error":{"code":"not_found","message":"方案不存在"}}"#.to_string(),
        ),
        ("DELETE", target) if target == format!("/solutions/{ID_ROOT}") => {
            (200, "OK", format!(r#"{{"deleted":"{ID_ROOT}"}}"#))
        }
        _ => (
            404,
            "Not Found",
            r#"{"error":{"code":"not_found","message":"方案不存在"}}"#.to_string(),
        ),
    });
    let token = [("QTCONSULT_TOKEN", TOKEN)];

    let create_file = write_file(
        r#"{"name":"vibe-coding-new","title":"新方案","description":"摘要","content":"正文"}"#,
    );
    let create_path = create_file.to_str().unwrap();
    let output = run_cli(&server, &["solution", "create", create_path], &token);
    assert!(output.status.success(), "{}", stderr(&output));
    assert_eq!(
        stdout(&output),
        format!("已新建 vibe-coding-new（{ID_NEW}）\n")
    );
    let posts = server
        .requests()
        .into_iter()
        .filter(|req| req.method == "POST" && req.target == "/solutions")
        .collect::<Vec<_>>();
    assert_eq!(posts.len(), 1);
    assert_eq!(
        posts[0].headers.get("authorization").map(String::as_str),
        Some(&format!("Bearer {TOKEN}")[..])
    );
    assert!(posts[0].body.contains(r#""name":"vibe-coding-new""#));
    assert!(posts[0].body.contains(r#""title":"新方案""#));

    let update_file = write_file(
        r#"{"name":"devops-engineering","title":"更新后的工程","description":"摘要","content":"正文"}"#,
    );
    let update_path = update_file.to_str().unwrap();
    let output = run_cli(
        &server,
        &["solution", "update", "devops-engineering", update_path],
        &token,
    );
    assert!(output.status.success(), "{}", stderr(&output));
    assert_eq!(
        stdout(&output),
        format!("已替换 devops-engineering（{ID_ROOT}）\n")
    );
    let puts = server
        .requests()
        .into_iter()
        .filter(|req| req.method == "PUT" && req.target == format!("/solutions/{ID_ROOT}"))
        .collect::<Vec<_>>();
    assert_eq!(puts.len(), 1);
    assert_eq!(
        puts[0].headers.get("authorization").map(String::as_str),
        Some(&format!("Bearer {TOKEN}")[..])
    );
    assert!(puts[0].body.contains(&format!(r#""id":"{ID_ROOT}""#)));

    let mismatch_file = write_file(&format!(
        r#"{{"id":"{ID_VIBE}","name":"devops-engineering","title":"更新后的工程","description":"摘要","content":"正文"}}"#
    ));
    let output = run_cli(
        &server,
        &[
            "solution",
            "update",
            "devops-engineering",
            mismatch_file.to_str().unwrap(),
        ],
        &token,
    );
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains("与目标"));
    assert_eq!(
        server.count("PUT", &format!("/solutions/{ID_ROOT}")),
        1,
        "id 不一致不应发出 PUT"
    );

    let invalid_file =
        write_file(r#"{"name":"bad","title":"","description":"摘要","content":"正文"}"#);
    let output = run_cli(
        &server,
        &["solution", "create", invalid_file.to_str().unwrap()],
        &token,
    );
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains("方案不合规：title is required"));
    assert_eq!(
        server.count("POST", "/solutions"),
        1,
        "领域校验不过不应发出 POST"
    );

    let output = run_cli(
        &server,
        &["solution", "delete", "devops-engineering"],
        &token,
    );
    assert!(output.status.success(), "{}", stderr(&output));
    assert_eq!(
        stdout(&output),
        format!("已删除 devops-engineering（{ID_ROOT}）\n")
    );
    assert_eq!(server.count("DELETE", &format!("/solutions/{ID_ROOT}")), 1);

    let missing_update_file = write_file(&format!(
        r#"{{"id":"{ID_VIBE}","name":"vibe-coding","title":"AI 编程","description":"摘要","content":"正文"}}"#
    ));
    let output = run_cli(
        &server,
        &[
            "solution",
            "update",
            ID_VIBE,
            missing_update_file.to_str().unwrap(),
        ],
        &token,
    );
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains(&format!("没有方案：{ID_VIBE}")));

    let no_auth_file = write_file(
        r#"{"name":"vibe-coding-new","title":"新方案","description":"摘要","content":"正文"}"#,
    );
    let output = run_cli(
        &server,
        &["solution", "create", no_auth_file.to_str().unwrap()],
        &[],
    );
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains("写方案要登录"));
    assert_eq!(
        server.count("POST", "/solutions"),
        1,
        "没有令牌不应发出 POST"
    );
}

#[test]
fn write_commands_read_token_from_shared_credentials() {
    let server = StubServer::start(|req| match (req.method.as_str(), req.target.as_str()) {
        ("POST", "/solutions") => (
            201,
            "Created",
            solution_json(ID_NEW, "shared-credential", None, "共享凭据"),
        ),
        _ => (
            404,
            "Not Found",
            r#"{"error":{"code":"not_found","message":"方案不存在"}}"#.to_string(),
        ),
    });
    let credentials_file = write_file(&format!(
        r#"{{"https://api.quanttide.com/qtcloud-auth":{{"token":"{TOKEN}"}}}}"#
    ));
    let file = write_file(
        r#"{"name":"shared-credential","title":"共享凭据","description":"摘要","content":"正文"}"#,
    );
    let output = run_cli(
        &server,
        &["solution", "create", file.to_str().unwrap()],
        &[("QTCLOUD_CREDENTIALS", credentials_file.to_str().unwrap())],
    );
    assert!(output.status.success(), "{}", stderr(&output));
    let posts = server
        .requests()
        .into_iter()
        .filter(|req| req.method == "POST" && req.target == "/solutions")
        .collect::<Vec<_>>();
    assert_eq!(posts.len(), 1);
    assert_eq!(
        posts[0].headers.get("authorization").map(String::as_str),
        Some(&format!("Bearer {TOKEN}")[..])
    );
}

#[test]
fn http_and_transport_failures_become_standard_errors() {
    let server = StubServer::start(|_| {
        (
            500,
            "Internal Server Error",
            r#"{"error":{"code":"internal","message":"boom"}}"#.to_string(),
        )
    });
    let output = run_cli(&server, &["solution", "list"], &[]);
    assert_eq!(output.status.code(), Some(1));
    let error = stderr(&output);
    assert!(error.contains("服务端回了 500："));
    assert!(error.contains("boom"));

    let server = StubServer::start(|_| (200, "OK", "not-json".to_string()));
    let output = run_cli(&server, &["solution", "list"], &[]);
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains("连不上服务端：数据面给的清单读不出来"));

    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap();
    drop(listener);
    let output = run_cli_at(&format!("http://{addr}"), &["solution", "list"], &[]);
    assert_eq!(output.status.code(), Some(1));
    assert!(stderr(&output).contains("连不上服务端："));

    let server = StubServer::start(|req| match (req.method.as_str(), req.target.as_str()) {
        ("POST", "/solutions") => (
            409,
            "Conflict",
            r#"{"error":{"code":"conflict","message":"同 id 的方案已存在"}}"#.to_string(),
        ),
        _ => (
            404,
            "Not Found",
            r#"{"error":{"code":"not_found","message":"方案不存在"}}"#.to_string(),
        ),
    });
    let file = write_file(
        r#"{"id":"99999999-9999-4999-8999-999999999999","name":"dup","title":"重复","description":"摘要","content":"正文"}"#,
    );
    let output = run_cli(
        &server,
        &["solution", "create", file.to_str().unwrap()],
        &[("QTCONSULT_TOKEN", TOKEN)],
    );
    assert_eq!(output.status.code(), Some(1));
    let error = stderr(&output);
    assert!(error.contains("服务端回了 409："));
    assert!(error.contains("同 id 的方案已存在"));
}
