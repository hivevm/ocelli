//! Verifies: GIT-remotes-through-libgit2-transports, Q-6
//!
//! A transfer over SSH refuses a server whose host key the developer's `known_hosts` revokes,
//! before it offers a credential, and one that it cannot sign in to without an SSH agent with a
//! reason that names the agent. The server is OpenSSH's `sshd`, started for each connection on
//! the socket the test accepted, since only a server that proves it holds the key gets as far as
//! the check. libssh2 reads `known_hosts` from `HOME`, which holds for the whole process: each
//! fetch runs in this test binary started again with a `HOME` of its own.

#![allow(
    clippy::disallowed_methods,
    reason = "a test sets a repository up by hand, the way a developer would"
)]
// The Dev Container and the Linux jobs of CI install the server.
#![cfg(target_os = "linux")]

mod support;
use ocelli_core::port::{RepositoryWriter, Write};
use ocelli_git::GitWriter;
use std::net::TcpListener;
use std::os::fd::OwnedFd;
use std::path::Path;
use std::process::Command;
use support::{Scratch, git};

/// Names the repository to fetch in, in the process started for one fetch.
const FETCH_IN: &str = "OCELLI_TEST_FETCH_IN";

/// `sshd` with a host key of its own made in `dir`, and `settings` added to its configuration,
/// serving every connection to the port returned, beside the key as `known_hosts` writes it.
fn ssh_server(dir: &Path, settings: &str) -> (u16, String) {
    let sshd = Path::new("/usr/sbin/sshd");
    assert!(
        sshd.exists(),
        "this test needs sshd: install openssh-server, or rebuild the Dev Container"
    );
    let key = dir.join("host_key");
    let made = Command::new("ssh-keygen")
        .args(["-q", "-t", "ed25519", "-N", "", "-C", "", "-f"])
        .arg(&key)
        .status()
        .unwrap();
    assert!(made.success());
    let public = std::fs::read_to_string(dir.join("host_key.pub")).unwrap();
    let config = dir.join("sshd_config");
    std::fs::write(
        &config,
        format!(
            "HostKey {}\nUsePAM no\nPidFile none\nLogLevel ERROR\n{settings}",
            key.display()
        ),
    )
    .unwrap();
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let port = listener.local_addr().unwrap().port();
    // What keeps it from starting it says on this test's standard error; its exit status says
    // only that the client hung up.
    std::thread::spawn(move || {
        for stream in listener.incoming().flatten() {
            let out = stream.try_clone().unwrap();
            let _ = Command::new(sshd)
                .args(["-i", "-e"])
                .arg("-f")
                .arg(&config)
                .stdin(OwnedFd::from(stream))
                .stdout(OwnedFd::from(out))
                .status();
        }
    });
    (port, public.trim().to_string())
}

/// What a fetch of `origin` in `repo` is refused with, by a developer whose `known_hosts` holds
/// `known_hosts`, with no SSH agent. The fetch runs in `a_revoked_host_key_is_refused`, started
/// again by its name, whichever test asks.
fn refusal(repo: &Path, home: &Path, known_hosts: &str) -> String {
    std::fs::create_dir_all(home.join(".ssh")).unwrap();
    std::fs::write(home.join(".ssh").join("known_hosts"), known_hosts).unwrap();
    let out = Command::new(std::env::current_exe().unwrap())
        .args(["--exact", "--nocapture", "a_revoked_host_key_is_refused"])
        .env(FETCH_IN, repo)
        .env("HOME", home)
        .env_remove("SSH_AUTH_SOCK")
        .output()
        .unwrap();
    assert!(out.status.success(), "{out:?}");
    String::from_utf8(out.stdout).unwrap()
}

#[test]
fn a_revoked_host_key_is_refused() {
    if let Some(repo) = std::env::var_os(FETCH_IN) {
        let fetch = Write::Fetch {
            remote: "origin".into(),
        };
        println!("{}", GitWriter.write(Path::new(&repo), &fetch).unwrap_err());
        return;
    }
    let scratch = Scratch::new("revoked");
    let (port, key) = ssh_server(&scratch.0, "");
    let (repo, home) = (scratch.0.join("repo"), scratch.0.join("home"));
    std::fs::create_dir_all(&repo).unwrap();
    git(&repo, &["init", "--quiet"]);
    let url = format!("ssh://git@127.0.0.1:{port}/r.git");
    git(&repo, &["remote", "add", "origin", &url]);

    // Known and not revoked, the key is taken, and the server is asked to let the developer in.
    // With no agent, the server asks for a password: Ocelli does not answer it, and the refusal
    // names the agent the developer needs, not the https a password would need.
    let known = format!("[127.0.0.1]:{port} {key}\n");
    let taken = refusal(&repo, &home, &known);
    assert!(
        taken.contains("Ocelli did not answer origin's request for credentials"),
        "{taken}"
    );
    assert!(taken.contains("SSH agent that holds your key"), "{taken}");
    assert!(!taken.contains("https"), "{taken}");

    // The same key on a revoked line too: libssh2 alone would take it still.
    let revoked = refusal(&repo, &home, &format!("{known}@revoked * {key}\n"));
    assert!(revoked.contains("its host key is revoked in"), "{revoked}");
}

#[test]
fn without_an_agent_a_server_that_takes_only_keys_names_the_agent_it_needs() {
    let scratch = Scratch::new("keys-only");
    let only_keys = "PasswordAuthentication no\nKbdInteractiveAuthentication no\n";
    let (port, key) = ssh_server(&scratch.0, only_keys);
    let (repo, home) = (scratch.0.join("repo"), scratch.0.join("home"));
    std::fs::create_dir_all(&repo).unwrap();
    git(&repo, &["init", "--quiet"]);
    let url = format!("ssh://git@127.0.0.1:{port}/r.git");
    git(&repo, &["remote", "add", "origin", &url]);

    // The server asks for nothing but a key, and no agent gives one: the server refused, and the
    // reason names the agent, not a credential helper, which is never asked over SSH.
    let said = refusal(&repo, &home, &format!("[127.0.0.1]:{port} {key}\n"));
    assert!(said.contains("origin refused the credentials"), "{said}");
    assert!(said.contains("the SSH agent gave no key"), "{said}");
    assert!(said.contains("an SSH agent that holds your key"), "{said}");
    assert!(!said.contains("helper"), "{said}");
}
