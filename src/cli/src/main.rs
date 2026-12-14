use std::path::PathBuf;
use std::process::ExitCode;
use std::{env, fs};

use clap::Parser;
use qtconsult::{Cli, Commands, run_solution};
use quanttide_agent::llm::{CompleteOptions, LLM};
use quanttide_agent::message::Message;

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

fn finish(result: Result<(), String>) -> ExitCode {
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("{error}");
            ExitCode::FAILURE
        }
    }
}

fn main() -> ExitCode {
    let Cli {
        provider,
        auth,
        command,
    } = Cli::parse();
    match command {
        Commands::Requirement { input, output } => finish(md_to_file(
            input,
            output,
            "JSON requirement 字段：客户诉求、现状、确认状态",
        )),
        Commands::Research { input, output } => finish(md_to_file(
            input,
            output,
            "JSON research 字段：调研发现、领域归属、因果与依赖",
        )),
        Commands::Decision { input, output } => finish(md_to_file(
            input,
            output,
            "JSON decision 字段：候选方案、对比维度、客户倾向、沟通记录",
        )),
        Commands::Execution { input, output } => finish(md_to_file(
            input,
            output,
            "JSON execution 字段：任务、责任人、进度、阻塞",
        )),
        Commands::Solution { command } => {
            run_solution(&command, provider.as_deref(), auth.as_deref())
        }
    }
}
