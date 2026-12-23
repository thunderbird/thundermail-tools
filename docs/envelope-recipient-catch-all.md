# Envelope recipient on catch-all mail

Date of the tests: 2026-12-10.

## Question

A catch-all domain (`glamrocnamecheap.com`) delivers every address to one mailbox
(`mailbox@example.com`). Does any header that Thundermail wrote say which
address the sender used? The sender wanted an ORCPT-style (original recipient)
record.

## Answer

Until Stalwart 1.2.2, no header that Thundermail wrote prints the original
envelope recipient. The `Delivered-To` header shows the mailbox after the
catch-all rewrite. Stalwart 1.2.2 and later add `X-Original-To: <original RCPT
TO>` next to `Delivered-To` whenever the recipient was rewritten. A rewrite
happens for a catch-all, a sub-address, an alias, or a masked address. The
private issue
[thunderbird/private-issue-tracking#61](https://github.com/thunderbird/private-issue-tracking/issues/61)
tracks this. Until Thundermail runs 1.2.2 or later, a user Sieve script gives
the same header (see "Stopgap: a Sieve script"), and you can prove the
original address by comparison.

Stalwart 0.15 recorded the original address in `Delivered-To`. Stalwart 0.16
rewrites the envelope recipient to the catch-all address and keeps the
original only as the DSN ORCPT. Thundermail moved to 0.16 on 2026-11-19.
Stalwart 1.0 and later cannot upgrade in place from 0.16, so the fix depends on
the 1.x migration.

## Workaround until Stalwart 1.2.2

The comparison below proves an address. It does not reveal one. If the To header
holds the address and Thundermail reports a match, as in test 1, the comparison
works. For Bcc mail, mailing lists, and messages with several recipients, the
result is "no match" and you learn no address. After the upgrade, read the new
header and stop using the comparison.

## Stopgap: a Sieve script (tested 2026-12-10)

A user Sieve script copies the original recipient into `X-Original-To`. The
script is `sieve/x-original-to.sieve`. The install steps and the test plan are in
`docs/sieve-orcpt-stopgap.md`. Roland ran the tests on a test account on
production. The repository `thundermail-deploy` sets Stalwart 0.16.27 for
production, and the team confirmed this version. The script writes the same
header that Stalwart 1.2.2 will write.

The script works in three steps. It deletes any `X-Original-To` line that the
sender wrote. It copies the original recipient (`orcpt`) and removes the
`rfc822;` prefix. If there is no `orcpt`, as for an alias, it copies the
envelope recipient.

Results of the tests, with the third version of the script:

- Test 0, upload: pass. The server accepted `editheader`.
- Test 1, catch-all: pass. The header reads `catchalltest@glamrocnamecheap.com`.
- Test 2, alias: pass. The first version gave no header, because an alias has
  no `orcpt`. The envelope recipient of an alias is the alias, so the fallback
  works.
- Test 3, sub-address: pass. The tag stays in `X-Original-To`, and
  `Delivered-To` drops it.
- Test 3b, sub-address on the catch-all domain: pass, with the tag.
- Test 4, direct address: pass. The header matches `Delivered-To`.
- Test 5, Bcc: pass. The header shows the Bcc address. The comparison
  workaround fails here.
- Test 6, two recipients: pass. The copy in the mailbox shows only its own
  address. The other account has no script, so its copy is not checked.
- Test 7, forged `X-Original-To`: pass. The script deletes the forged line. A
  control message to an account without the script kept the forged line, so the
  forged line reaches Stalwart.
- Test 7b, forged `Delivered-To`: fail. Stalwart does not remove the line. The
  copy has two `Delivered-To` lines, and the real line comes first.
- Test 8, mailing list: a Google Group copy shows the subscribed address in
  `X-Original-To` and the group address in `To`. Nobody tested Topicbox or
  Discourse.

What this means for a Thundermail subscriber:

- A filter in Thunderbird Desktop on `X-Original-To` is safe, because the
  script removes any line that the sender wrote.
- A filter on `Delivered-To` is not safe, because a sender can add a second
  line. Nobody tested which line Thunderbird reads.
- The spam symbol `FORGED_RECIPIENTS` appeared for Bcc mail and added 2.00
  points. The message was still ham. The script does not read spam symbols.

Limits:

- A subscriber needs a ManageSieve client. The web interface has no Sieve
  editor. Port 4190 uses implicit TLS, and the Sieve Reloaded add-on asks for
  STARTTLS. The setup has been tested only on macOS, and it needs a patched
  add-on and `socat` there. See `docs/sieve-reloaded-macos-setup.md`. Linux and
  Windows are open in thunderbird/thundermail-tools#3 and #4.
- The tests with a Topicbox list and a Discourse mailing list are open.

## Test 1: To header and envelope recipient are the same

Roland sent a message from Gmail, with `To: catchalltest@glamrocnamecheap.com`.

Thundermail added these spam symbols:

- `TO_MATCH_ENVRCPT_ALL (0.00)`: every To header address matches an envelope
  recipient.
- `RCPT_COUNT_ONE (0.00)`: the message has one recipient.

The To header names `catchalltest@glamrocnamecheap.com`, so the envelope recipient was
`catchalltest@glamrocnamecheap.com`.

## Test 2: Bcc, so the To header differs from the envelope recipient

Roland sent a message from Thunderbird with `To: external@example.com` and
`Bcc: catchalltest@glamrocnamecheap.com`. In the real test, the To address was
a Gmail address.

Thundermail added `FORGED_RECIPIENTS (+2.00)` and `FREEMAIL_TO`, and
`TO_MATCH_ENVRCPT_ALL` did not appear. The To header and the envelope recipient
differed, and the symbols changed to show it.

## Proof by comparison

Thundermail does not print the envelope recipient. It does report whether the
envelope recipient equals the To header. You read the To header yourself. If
Thundermail reports a match, the envelope recipient equals what the To header
says.

The proof holds under two conditions:

1. Thundermail compares the To header with the original envelope recipient,
   before the catch-all rewrite. Test 2 supports this. After the rewrite, the
   envelope address is `mailbox@example.com` in both tests, so the result
   stays the same in both. The result differed, so the comparison happens
   before the rewrite.
2. You trust the finding. Thundermail wrote the symbols, so the sender cannot
   forge them.

## Weaker evidence

- The `To` header is only the claim of the sender. The DKIM signature covers it,
  but the signer is the sender's domain.
- The `Received: ... for <catchalltest@glamrocnamecheap.com>` line was written by Google,
  the previous hop. It is trustworthy only as far as you trust Google. Some
  hops write no `for` clause. In test 2, the line from `smtp.gmail.com` has no
  `for` clause, and only the later Google relay line names
  `catchalltest@glamrocnamecheap.com`.

## Open questions

Tracking issue:
[thunderbird/thundermail-tools#1](https://github.com/thunderbird/thundermail-tools/issues/1).

- Does `X-Original-To` appear on stage for a catch-all, an alias, and a `+tag`
  address? Issue #61 lists this test as not done. Record the result here.
- Does a user Sieve script that reads `envelope "orcpt"` work as a stopgap?
  Yes, on production with Stalwart 0.16.27. See "Stopgap: a Sieve script".
- Thundermail runs Stalwart 0.16 today (Roland, 2026-12-10). The repository
  `thundermail-deploy` sets 0.16.27. Record the date of the upgrade to 1.2.2
  or later here.
- After the upgrade, remove the Sieve script, and test the built-in
  `X-Original-To`. Find out whether it resists a forged line, because the
  script deletes a forged line today.
- Is the symbol behavior the same for a message with several recipients?
  Result of the test on 2026-12-10: Roland sent a message with
  `To: catchalltest@glamrocnamecheap.com, nemo@thundermail.com`. Gmail made one
  delivery with two envelope recipients (`RCPT_COUNT_TWO`, `RCVD_COUNT_TWO`).
  Thundermail wrote `TO_MATCH_ENVRCPT_SOME` and not `TO_MATCH_ENVRCPT_ALL`.
  The workaround fails here. `SOME` does not say which address matched, so it
  does not prove `catchalltest@glamrocnamecheap.com`. Open point: find out why `ALL` did
  not appear, for example because `nemo@thundermail.com` is not an envelope
  match.
