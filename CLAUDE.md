# CLAUDE.md

Guidance for Claude Code (claude.ai/code) in this repository.

## Purpose

Public repository `thunderbird/thundermail-tools`. It holds small utilities and
findings for Thundermail, the email service that Thunderbird runs on Stalwart
Mail Server. The infrastructure code is in the separate `mailstrom` repository
(`/Users/roland/Documents/GIT/mailstrom`). Do not put infrastructure code here.
Roland created it on 2026-12-10. The catch-all header findings did not belong
in `thunderbird-desktop-metrics-and-reports`.

## Decisions (made 2026-12-10)

- The repository lives in the `thunderbird` organization. It was private
  until 2026-12-23, when it became public (issue #8).
- Do not commit personal email addresses. Use `nemo@thundermail.com`,
  `mailbox@example.com`, `external@example.com`, and addresses on the
  catch-all domain `glamrocnamecheap.com`, for example `catchalltest@` and
  `testalias@`.
- The name `thundermail-tools` matches the `support-tools` and
  `desktop-support-tools` repositories.
- The first finding is `docs/envelope-recipient-catch-all.md`. In short: no
  Thundermail header prints the original envelope recipient, but
  `TO_MATCH_ENVRCPT_ALL` against `FORGED_RECIPIENTS` proves it by comparison.
  This is a workaround only. Stalwart 1.2.2 and later add
  `X-Original-To: <original RCPT TO>` (private issue
  thunderbird/private-issue-tracking#61). Thundermail runs Stalwart 0.16 today
  (2026-12-10). After the upgrade, test the header on stage and update the
  note.
- Strip IP addresses of private people from pasted headers before you commit
  them. Keep only the header lines that the argument needs.

## Roland's working rules

- Python: use `uv` everywhere (`uv run script.py`, `uv add`). Give a new
  standalone script a PEP 723 metadata block. If a script reads files that you
  did not write, use `uv run python -I`.
- Write replies and documents in plain English: short sentences, active voice,
  no contractions, no em-dashes, no emoji.
- If Roland does not ask, do not commit or push.
- Say which files change, and what a paid call costs, before broad changes.
- Roland prefers to approve each `uv run` prompt. Do not propose allowlist
  additions.
