# A fetch over SSH without an agent is refused as "not https"

Observed by ticket 07 of the revision of 2026-12-19, in `crates/git/src/remote.rs`,
`helper_may_answer_for`.

With no SSH agent running, a server whose host key is known is asked for a password, and the fetch
is refused with "credentials are sent over https only, and this remote is not". The refusal is
right, since a password goes over https only
([GIT-remotes-through-libgit2-transports](../adr/GIT-remotes-through-libgit2-transports.md)). The
reason misleads: the developer needs an SSH agent that holds their key, and the message does not say
so. `crates/git/tests/revoked_host_key.rs` shows the case.
