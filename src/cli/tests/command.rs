//! 命令树形状测试：solution 五动词与标准库 API 参考一致，转换命令不变。

use std::path::Path;

use clap::Parser;
use qtconsult::{Cli, Commands, SolutionCommand};

fn parse(args: &[&str]) -> Cli {
    Cli::try_parse_from(args).unwrap()
}

#[test]
fn solution_verbs_accept_positional_file_and_target() {
    let Cli {
        command: Commands::Solution { command },
        ..
    } = parse(&[
        "qtconsult",
        "solution",
        "list",
        "--parent",
        "devops-engineering",
    ])
    else {
        panic!("应当是 solution list");
    };
    assert!(
        matches!(command, SolutionCommand::List { parent: Some(parent) } if parent == "devops-engineering")
    );

    let Cli {
        command: Commands::Solution { command },
        ..
    } = parse(&["qtconsult", "solution", "get", "devops-engineering"])
    else {
        panic!("应当是 solution get");
    };
    assert!(matches!(command, SolutionCommand::Get { target } if target == "devops-engineering"));

    let Cli {
        command: Commands::Solution { command },
        ..
    } = parse(&["qtconsult", "solution", "create", "vibe.json"])
    else {
        panic!("应当是 solution create");
    };
    assert!(
        matches!(command, SolutionCommand::Create { file } if file.as_path() == Path::new("vibe.json"))
    );

    let Cli {
        command: Commands::Solution { command },
        ..
    } = parse(&[
        "qtconsult",
        "solution",
        "update",
        "vibe-coding",
        "vibe.json",
    ])
    else {
        panic!("应当是 solution update");
    };
    assert!(matches!(
        command,
        SolutionCommand::Update { target, file }
            if target == "vibe-coding" && file.as_path() == Path::new("vibe.json")
    ));

    let Cli {
        command: Commands::Solution { command },
        ..
    } = parse(&["qtconsult", "solution", "delete", "vibe-coding"])
    else {
        panic!("应当是 solution delete");
    };
    assert!(matches!(command, SolutionCommand::Delete { target } if target == "vibe-coding"));
}

#[test]
fn update_rejects_legacy_file_flag() {
    assert!(
        Cli::try_parse_from([
            "qtconsult",
            "solution",
            "update",
            "vibe-coding",
            "-f",
            "vibe.json"
        ])
        .is_err()
    );
}

#[test]
fn global_data_plane_args_are_accepted() {
    let cli = parse(&[
        "qtconsult",
        "--provider",
        "http://localhost:8080",
        "--auth",
        "http://localhost:8081/qtcloud-auth",
        "solution",
        "list",
    ]);
    assert_eq!(cli.provider.as_deref(), Some("http://localhost:8080"));
    assert_eq!(
        cli.auth.as_deref(),
        Some("http://localhost:8081/qtcloud-auth")
    );
}

#[test]
fn conversion_commands_keep_their_flags() {
    let cli = parse(&[
        "qtconsult",
        "requirement",
        "-i",
        "notes.md",
        "-o",
        "requirement.json",
    ]);
    assert!(matches!(
        cli.command,
        Commands::Requirement { input, output }
            if input.as_path() == Path::new("notes.md")
                && output.as_path() == Path::new("requirement.json")
    ));
}
