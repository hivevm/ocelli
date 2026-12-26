# SSH refusals name a credential helper, and blame the remote for Ocelli's own refusal

Observed by the review of the branch `fix/backlog-dependabot-and-ssh-agent` on 2026-12-26, in
`crates/git/src/remote.rs`, `Tried::credentials` and `refusal`.

- With no SSH agent, a server that takes keys only ends in "neither the SSH agent nor a credential
  helper of your configuration gave credentials the server accepted". Over SSH no helper is ever
  asked, and the reason does not say that an agent holding the key is needed.
- `refusal` puts "<remote> refused the credentials:" before every `ErrorCode::Auth`. That includes
  the refusals `Tried::credentials` makes itself before anything is sent, so the message renames
  Ocelli's refusal as one the remote made.
