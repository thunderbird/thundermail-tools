# Sieve stopgap for the original envelope recipient

Status: draft, not tested. Date of the draft: 2026-12-10.

Tracking issue:
[thunderbird/thundermail-tools#1](https://github.com/thunderbird/thundermail-tools/issues/1).

## Purpose

Stalwart 1.2.2 and later add `X-Original-To` to rewritten mail. Thundermail
runs Stalwart 0.16 today. Private issue
[thunderbird/private-issue-tracking#61](https://github.com/thunderbird/private-issue-tracking/issues/61)
says that a user Sieve script (a server-side mail filter) can read the original
recipient with `envelope "orcpt"` since Stalwart 0.16.6. Nobody tested this.
The script below writes the same header that 1.2.2 will write. The customer
then needs no change after the upgrade.

## Script

```sieve
require ["envelope", "envelope-dsn", "editheader", "variables"];

# Remove any header that the sender wrote. A sender can forge it.
deleteheader :is "X-Original-To";

# Copy the original recipient into the header. Remove the address type
# (rfc822;) when it is present. The match is not case sensitive.
if envelope :matches "orcpt" "rfc822;*" {
    addheader :last "X-Original-To" "${1}";
} elsif envelope :matches "orcpt" "*" {
    addheader :last "X-Original-To" "${1}";
# An alias has no original recipient. Use the envelope recipient.
} elsif envelope :matches "to" "*" {
    addheader :last "X-Original-To" "${1}";
}
```

The `orcpt` envelope part needs the `envelope-dsn` extension, and `${1}` needs
the `variables` extension. On 2026-12-10, the server listed both, and it listed
`editheader`. The value of `orcpt` has the form `rfc822;address`, which test 1 showed on
2026-12-10. The script removes the `rfc822;` prefix, so the header holds only
the address, as in Stalwart 1.2.2. If the type is not `rfc822`, the script
keeps the whole value. An alias has no `orcpt`, so the script then uses the
envelope recipient, which test 2b showed for an alias.

## Install

Status: not tested. The `mailstrom` configuration enables the `managesieve`
service on port 4190 for production and stage. ManageSieve (RFC 5804) is the
standard protocol that uploads Sieve scripts. The Thundermail web interface has
no Sieve editor today (Roland, 2026-12-10). A subscriber needs a ManageSieve
client, the mail server name, and the account login.

Steps for the subscriber, after the open points below are settled:

1. Open a ManageSieve client, for example a Sieve add-on for Thunderbird
   Desktop. On macOS, read `docs/sieve-reloaded-macos-setup.md` first,
   because the prebuilt bridge of the Sieve Reloaded add-on does not start.
2. Enter the Thundermail mail server name, port 4190, and the account login. If
   the client asks for the connection security, select implicit TLS (SSL/TLS)
   and not STARTTLS.
3. Create a script, paste the script from this note, and save it.
4. Make the script active. ManageSieve servers usually run one active script.
5. Send a test message to the catch-all address and read its source.

Open points to settle before the customer tries this:

- Port 4190 is open in production. On 2026-12-10, Roland ran
  `nc -vz mail.thundermail.com 4190` and the output said "succeeded". The test
  proves the TCP connection only. Run the same command again with the host name
  that a subscriber uses. If the connection fails, make sure that the security
  groups, the load balancer, and the DNS name allow port 4190.
- Does the account login work on ManageSieve? Connect a ManageSieve client to
  `mail.thundermail.com` on port 4190 with the account email and password. If
  the login succeeds and the client lists the scripts (an empty list is fine),
  the login works. If the login fails, try an app password (a separate
  password for one app) from the account configuration, and record the result in
  issue #1. Nobody tested whether Thundermail offers app passwords or
  requires two-factor login on ManageSieve. To test from the command line, run
  `openssl s_client -connect mail.thundermail.com:4190 -crlf` to see the `SASL`
  login methods. Do not add `-starttls`, because the port uses implicit TLS. Do
  not type a real password into a shell command, because it stays in the shell
  history. Result (2026-12-10): the server offers `SASL` PLAIN, OAUTHBEARER,
  and XOAUTH2. The login itself is not tested. Result (2026-12-10, later): the login worked in Sieve Reloaded.
- Port 4190 uses implicit TLS (TLS from the first byte). The `mailstrom`
  template sets `tls.implicit=true` for `managesieve`. On 2026-12-10,
  `openssl s_client -starttls sieve` failed. The server sent no STARTTLS
  capability and 0 bytes. Does the ManageSieve client of the
  subscriber support implicit TLS? Nobody tested the Thunderbird Sieve add-on. A
  client that supports only STARTTLS cannot connect.
  If the client supports only STARTTLS, run a local TLS wrapper: `socat
  TCP-LISTEN:14190,bind=127.0.0.1,fork OPENSSL:mail.thundermail.com:4190`. Then
  connect the client to `127.0.0.1` on port 14190 without TLS. The client can
  refuse a password login on a connection without TLS. Record the client name,
  its version, and the result in issue #1.
  Result (2026-12-10, macOS): Sieve Reloaded 1.0.0 connected on Thunderbird
  162. It used `socat` 1.8.1.3 and a bridge built from source (0.2.0). It
  also used a patched add-on copy that does not ask for STARTTLS. The steps
  are in `docs/sieve-reloaded-macos-setup.md`.
  Result (2026-12-10):
  `openssl s_client -connect mail.thundermail.com:4190 -crlf` completed the TLS
  1.3 handshake. The server presented a valid certificate for
  `*.thundermail.com`, issued by Amazon, and the verification was OK. A
  second run with `-quiet -ign_eof` showed the capability list.
- Which Stalwart version does Thundermail run in production? The notes say 0.16,
  and issue #61 says that `orcpt` works since 0.16.6. Read the image tag in the
  deployed `mailstrom` configuration, or look in the Stalwart admin interface.
  Result (2026-12-10): the ManageSieve greeting shows
  `IMPLEMENTATION "Stalwart ManageSieve"` and no version. `VERSION "1.0"` is
  the protocol version.
  Roland asked for the version in the Matrix room `Services Support Captain` on
  2026-12-10, and the answer is pending:
  https://matrix.to/#/!IQGaL5Tfj-SU2SXg9iXFcyoSLW7l86d5XJ80vWazWQY/$72G9es2yQKZPzB853EbitcE57QM-2Z_Hq4q-zqTVf8k?via=mozilla.org
  Result (2026-12-10): production runs in Kubernetes, and the repository
  `thunderbird/mailstrom` is out of date. The repository
  `thunderbird/thundermail-deploy` sets `newTag: v0.16.27` for
  `stalwartlabs/stalwart` in `overlays/tb-prod/kustomization.yaml` and in
  `overlays/tb-stage-thundermail/kustomization.yaml`. Version 0.16.27 is later
  than 0.16.6. This is the configuration on `main`, not the state of the
  cluster, so the answer in Matrix stays pending.
  The team told Roland on 2026-12-10 that the version is 0.16.27. This matches
  `newTag`. Nobody knows yet whether `newTag` is the tag that the cluster
  runs.
- Does a user script run `editheader` on Stalwart 0.16? Test 0 answers this.
  Result (2026-12-10): the capability list includes `editheader`, `envelope`,
  `envelope-dsn`, and `variables`. The server accepted the upload on 2026-12-10, so test 0 passes.

## Test plan

Run all tests on a dedicated test account, on stage or on production. Do not use
a subscriber account. Use one mailbox with a catch-all domain, one alias, and
one `+tag` address. Send each message from Gmail, and read the full source in
Thunderbird (Cmd+U).

Test 0: install the script. If the server rejects `editheader`, stop and record
the exact error in issue #1. The stopgap does not work on 0.16 in that case.
If the server accepts the script, go on to test 1.

Test 1: catch-all. Send a message to `catchalltest@glamrocnamecheap.com`. If the message
has `X-Original-To: catchalltest@glamrocnamecheap.com` and no prefix, the test passes.
Write down the exact value.
Result (2026-12-10, first script, before the strip): the header read
`X-Original-To: rfc822;catchalltest@glamrocnamecheap.com`. `Delivered-To` showed
`mailbox@example.com`. Result (2026-12-10, second script that removes the prefix): pass. The header
reads `X-Original-To: catchalltest@glamrocnamecheap.com`, with no prefix.
Result (2026-12-10, third script): pass. The header reads
`X-Original-To: catchalltest@glamrocnamecheap.com`, with no prefix.

Test 2: alias. Send a message to the alias address. If the header shows the
alias and not the mailbox, the test passes.
Result (2026-12-10, second script): fail. The message came from Gmail to
`testalias@glamrocnamecheap.com`, and it has no `X-Original-To` header. `Delivered-To`
shows `testalias@glamrocnamecheap.com`. A first try from `mailbox@example.com` also had
no header, but that was local delivery and not a valid test.
A control message to `catchalltest@glamrocnamecheap.com` at 18:05 still had
`X-Original-To: catchalltest@glamrocnamecheap.com`, so the script was active.
Belief, not tested (2026-12-10): for an alias that is created on
accounts.tb.pro, the customer can use normal Thunderbird Desktop filters,
because `Delivered-To` shows the alias in test 2. Bcc and several
recipients on an alias are not tested.
Result (2026-12-10, third script): pass. The header reads
`X-Original-To: testalias@glamrocnamecheap.com`, which is the alias.

Test 2b: envelope recipient of an alias. Add these lines to the end of the
active script, and save it:

```sieve
# Test only. Remove after test 2b.
if envelope :matches "to" "*" {
    addheader :last "X-Test-Envelope-To" "${1}";
}
```

Send a message to the alias. If the header `X-Test-Envelope-To` shows the
alias, the test passes. Send a second message to `catchalltest@glamrocnamecheap.com`,
and record both values. If the test passes, a Sieve rule can file mail into
a folder by the envelope recipient, which a sender cannot forge. Remove the
test lines when the test ends.
Result (2026-12-10): the alias message passes. The header reads
`X-Test-Envelope-To: testalias@glamrocnamecheap.com`, which is the alias. The catch-all message shows `X-Test-Envelope-To: mailbox@example.com`,
the mailbox, and `X-Original-To: catchalltest@glamrocnamecheap.com`. The catch-all
needs the original recipient (ORCPT), and an alias needs the envelope
recipient.

Test 3: sub-address. Send a message to `mailbox+tag@example.com`. If the
header shows the address with `+tag`, the test passes.
Result (2026-12-10, third script): pass. The message went to
`mailbox+test3tag@example.com`. The header reads
`X-Original-To: mailbox+test3tag@example.com`, with the tag.
`Delivered-To` shows `mailbox@example.com`, without the tag.

Test 3b: sub-address on the catch-all domain. Send a message to
`catchalltest+sampleplusaddress@glamrocnamecheap.com`. This test covers two rewrites, the
tag removal and the catch-all. If the header shows the full address with
`+sampleplusaddress`, the test passes. Record the exact value.
Result (2026-12-10, third script): pass. The header reads
`X-Original-To: catchalltest+sampleplusaddress@glamrocnamecheap.com`, with the tag.
`Delivered-To` shows `mailbox@example.com`.

Test 4: direct address. Send a message to `mailbox@example.com`. Record
whether the header shows the same address as `Delivered-To` or is absent.
Both results are acceptable.
Result (2026-12-10, third script): the header reads
`X-Original-To: mailbox@example.com`. It matches `Delivered-To`.

Test 5: Bcc. Send a message with `To: external@example.com` and
`Bcc: catchalltest@glamrocnamecheap.com`. If the header shows `catchalltest@glamrocnamecheap.com`,
the test passes. The comparison workaround cannot handle this case.
Result (2026-12-10, third script): pass. The header reads
`X-Original-To: catchalltest@glamrocnamecheap.com`, although the `To` header shows
`external@example.com`. The spam symbol `FORGED_RECIPIENTS` appears, so the
`TO_MATCH_ENVRCPT_ALL` workaround fails for Bcc, as expected.
Note on `FORGED_RECIPIENTS` (2026-12-10): in test 5, Stalwart added this
spam symbol with 2.00 points, because the `To` header did not match the
envelope recipient. The message still scored -17.90 and arrived as ham. The
script does not read spam symbols, so the symbol does not change
`X-Original-To`. Bcc mail from a sender without strong ham signals can score
higher, and the spam threshold is not known. This risk exists with or
without the script.

Test 6: several recipients. Send a message with
`To: catchalltest@glamrocnamecheap.com, nemo@thundermail.com`. If the copy in the mailbox
shows only the address that the server delivered to this mailbox, the test
passes. Record what the header shows for the other address.
Result (2026-12-10, third script): pass. The copy in the mailbox reads
`X-Original-To: catchalltest@glamrocnamecheap.com`. It does not mention
`nemo@thundermail.com`. The spam symbol `TO_MATCH_ENVRCPT_SOME` appears and
does not say which address matched, so only `X-Original-To` answers the
question. The account of `nemo@thundermail.com` has no script, so its copy is not checked.

Test 7: forged header. Send a message to `catchalltest@glamrocnamecheap.com` that already has
`X-Original-To: forged@example.com`. If the final message shows the true value
or no header, the test passes. If it shows the forged value, the test fails.
Result (2026-12-10, third script): invalid. The message did not carry a
valid forged line, because the preference `mail.compose.other.header`
held a value and not the header names. The message in the mailbox had one
`X-Original-To` line with the true value. Repeat the test.
Control (2026-12-10): a message with `X-Original-To: forged@example.com`
to `nemo@thundermail.com`, an account without the script, kept the forged
line. So the forged line reaches Stalwart, and Stalwart does not remove it.
The script must delete it. Repeat test 7 with the correct preference.
Result (2026-12-10, second run, third script): pass. The final message has
one `X-Original-To` line, and it reads `catchalltest@glamrocnamecheap.com`. The
forged value does not appear. The control above shows that the forged line
reaches Stalwart, so the script deleted it.

Test 7b: forged `Delivered-To`. Send a message to the alias `testalias@glamrocnamecheap.com` that already has
`Delivered-To: forged@example.com`. Read the full source. If the final message
never shows the forged value, the test passes. Record how many `Delivered-To`
lines the final message has, and which line comes first. A customer who
filters on `Delivered-To` needs this answer.

To add a header in Thunderbird Desktop, open Settings. In Thunderbird 162 and newer,
open Advanced settings. Before 162, open General
and choose Config Editor. Create a string preference `mail.compose.other.header` with the
value `Delivered-To,X-Original-To`. The preference holds only the header
names, and no values. Restart Thunderbird. In the compose
window, open the dropdown of an address row, choose the header, and type the
value. Not tested (2026-12-10): Gmail can remove or rewrite the line, so make
sure that the line is present in the message that arrives. If it is absent,
the test proves nothing.
Control (2026-12-10): the same message to `nemo@thundermail.com` also had
`Delivered-To: forged2@example.com`. The copy has two `Delivered-To` lines.
The real line comes first, and the forged line stays among the sender
headers. Stalwart does not remove a forged `Delivered-To` line, so a filter
on `Delivered-To` can be fooled.
Result (2026-12-10, alias, third script): fail. The message to
`testalias@glamrocnamecheap.com` has two `Delivered-To` lines. The first is the real line,
`testalias@glamrocnamecheap.com`. The second is the forged line `forged@example.com`.
`X-Original-To` shows the true value `testalias@glamrocnamecheap.com`.

Test 8: mailing list. Subscribe `catchalltest@glamrocnamecheap.com` to a list that
sends each subscriber its own copy, for example a Topicbox list, a Discourse
mailing list, or a Google Group. Post one message, and read the full source of
the copy. Record the
`To`, `Delivered-To`, and `X-Original-To` lines. This test has no pass
criterion, because the answer decides whether the customer needs the list
case.
Result (2026-12-10, third script, Google Group): the copy has the group
address in `To`, `Delivered-To: mailbox@example.com`, and
`X-Original-To: catchalltest@glamrocnamecheap.com`, which is the subscribed address.
The envelope sender is a group bounce address, and the script does not use
it. The spam symbols `TO_MATCH_ENVRCPT_ALL` and `TO_MATCH_ENVRCPT_SOME` do not
appear, so the comparison workaround fails for lists.

## Local test

A local test finds script errors before the test on the Thundermail server. It
does not replace that test, because only the Thundermail server version decides
whether `orcpt` works. Nobody tested the commands in this section.

Level 1: syntax test with Pigeonhole, the Sieve engine of Dovecot. Save the
script as `orcpt.sieve` and a sample message as `sample.eml`. Run `sieve-test`
with the script and the message. If your version has the `-a` option, pass the
original recipient with it. If `sieve-test` rejects `editheader` or
`orcpt`, the message is about Pigeonhole, not about Stalwart. Write the result
here and go on to level 2.

```sh
sieve-test -a catchalltest@glamrocnamecheap.com orcpt.sieve sample.eml
```

Level 2: a local Stalwart server. Install the same Stalwart version that
Thundermail runs, 0.16.6 or later. Create one test domain with a catch-all
address and one mailbox. Upload the script to the mailbox. Send a message to
the catch-all address with `swaks`, and read the source of the delivered
message.

```sh
swaks --server localhost:25 --from sender@example.test \
  --to catchalltest@example.test
```

If the delivered message has `X-Original-To: catchalltest@example.test`, the
script works on that version. Then repeat tests 1 to 7 of the test plan above on
the local server. Then go on to level 3, the final test.

Level 3: a dedicated test account on Thundermail production. Do not use a
subscriber account. Issue #7 holds the same steps as a checklist.

1. Make sure that the account has a catch-all domain, one alias, and one `+tag`
   address.
2. Run `nc -vz mail.thundermail.com 4190` from a network outside Thundermail.
   Replace the host name with the one that a subscriber uses. If the output does
   not say "succeeded", stop and record this in issue #1.
3. Make sure that the account login works on ManageSieve (app password or
   two-factor login).
4. Connect a ManageSieve client to the production mail server on port 4190,
   with implicit TLS (SSL/TLS) and not STARTTLS.
   If the client supports only STARTTLS, run a local TLS wrapper: `socat
   TCP-LISTEN:14190,bind=127.0.0.1,fork OPENSSL:mail.thundermail.com:4190`. Then
   connect the client to `127.0.0.1` on port 14190 without TLS. The client can
   refuse a password login on a connection without TLS. Record the client name,
   its version, and the result in issue #1.
5. Create a script, paste the script from this note, save it, and make it
   active. If the server rejects `editheader`, stop and record the exact error in
   issue #1.
6. Run tests 1 to 8 of the test plan above. Write down the exact `X-Original-To`
   value of each test.
7. Copy the results into `docs/envelope-recipient-catch-all.md` and into issue
   #1.
8. When the tests end, deactivate or delete the script in the test account.

## After the tests

1. Copy each result into `docs/envelope-recipient-catch-all.md` under the open
   questions.
2. If tests 1, 2, 3, and 5 pass, offer the script to the customer in ticket
   11662.
3. After the upgrade to 1.2.2 or later, remove the script and repeat tests 1 to 3
   against the built-in header.
