# Sieve Reloaded on macOS

This note explains how to run the Sieve Reloaded add-on for Thunderbird on
macOS and connect it to Thundermail ManageSieve. The add-on manages Sieve
scripts on a mail server. Roland tested the steps on Thunderbird 162 on macOS
(Apple silicon) on 2026-12-10, and the add-on connected to Thundermail.

## Summary

The add-on does not work out of the box with Thundermail on macOS. Three
problems block it. Each problem has a fix in this note.

1. The prebuilt bridge for macOS does not start. Install the bridge from
   source with `uv`.
2. If its folder is in `~/Documents`, the bridge fails. Keep the bridge in
   `~/Library/Application Support/SieveBridge`.
3. The add-on demands STARTTLS, but Thundermail uses implicit TLS. Run a local
   TLS wrapper with `socat`, and load a copy of the add-on with one line
   changed.

The setup needs four things at the same time: the `socat` window, the bridge,
a patched temporary add-on, and Thunderbird.

## What the add-on needs

Sieve Reloaded has two parts. The add-on gives the user interface. The
SieveBridgeClient is a separate program that opens the network connection to
the ManageSieve server. The add-on cannot connect without the bridge.

- Add-on: <https://github.com/remsrc/sieve>
- Bridge: <https://github.com/remsrc/sieve-bridge-client>

## Where the menu item is

Sieve Reloaded has no toolbar button. It adds **Sieve Message Filters** to the
**Tools** menu. On macOS with Thunderbird 162, the item shows only in the
menu bar at the top of the screen. It does not show in the application menu
inside the Thunderbird window. Click the main Thunderbird window first,
because the menu bar follows the window that has focus.

## Problem 1: the prebuilt bridge does not start

The prebuilt bridge is a single file made with PyInstaller. At each start it
unpacks itself into a temporary folder under `/var/folders`. The unpacked
`Python.framework` fails the macOS signature check, and macOS marks the
unpacked files as downloaded. The result is a dialog that says
Python.framework is damaged. Removing the quarantine flag from the bridge file
does not help, because each start creates new flagged files.

Evidence from 2026-12-10:

- The temporary folder held 128 files with `com.apple.quarantine`.
- `codesign -v --deep --strict` reported for `Python.framework`: "code has no
  resources but signature indicates they must be present".
- The bridge file has only an ad-hoc signature (no Apple developer identity).

The fix is the source install in the next section.

## Install the bridge from source

You need `uv` and a Git client.

Warning: do not put the bridge folder in `~/Documents`. On 2026-12-10 the
bridge started from Terminal, but Thunderbird reported "Native Messaging host
disconnected" and no process ran. After Roland moved the folder to
`~/Library/Application Support/SieveBridge`, the bridge connected. The likely
cause is the macOS privacy protection for `~/Documents`, but nobody confirmed
it with a log.

1. Clone the bridge into a new, empty folder.

   ```
   git clone https://github.com/remsrc/sieve-bridge-client.git \
     "$HOME/Library/Application Support/SieveBridge/sieve-bridge-client-src"
   cd "$HOME/Library/Application Support/SieveBridge/sieve-bridge-client-src"
   ```

2. Create the environment and install the bridge.

   ```
   uv sync
   ```

3. Register the bridge with Thunderbird. Use isolated mode, because the
   folder holds files that you did not write.

   ```
   uv run python -I -m sieve_bridge.install
   ```

   The command writes two files:

   - `~/Library/Application Support/SieveBridge/sieve-bridge-host` is a short
     shell script. It starts the bridge with the Python in the `.venv` folder.
   - `~/Library/Mozilla/NativeMessagingHosts/de.remsrc.sieve_bridge.json` is
     the Native Messaging manifest. It points to the launcher.

4. Quit Thunderbird with Cmd+Q and open it again.

Warning: the manifest has the same name as the one from the prebuilt bridge.
Step 3 overwrites it. To go back, copy the old file before step 3.

A virtual environment (`.venv`) does not survive a move. After you move the
folder, delete `.venv`, run `uv sync`, and run step 3 again.

To test the launcher, run
`~/Library/Application\ Support/SieveBridge/sieve-bridge-host < /dev/null`.
The command must exit with code 0 and print nothing.

If you installed the prebuilt bridge first, remove
`~/Library/Application Support/SieveBridgeClient/` and the downloaded
`SieveBridgeClient-install-macos` folder after the source install works.

## Problem 2: the add-on demands STARTTLS

Thundermail ManageSieve listens on `mail.thundermail.com` port 4190 with
implicit TLS (TLS from the first byte). The server does not advertise
STARTTLS (TLS that starts after a plain connection). The bridge and the add-on
both expect the STARTTLS style:

- The bridge connects in plain text first. Against port 4190 it waits for a
  greeting that never arrives, and the connection hangs.
- The add-on always asks for STARTTLS. It stops with the error "Server does
  not support a secure connection." The configuration screen has no option to
  change this.

The fix has two parts. A local `socat` process handles the TLS, and a patched
copy of the add-on does not ask for STARTTLS.

### Run the TLS wrapper

Install `socat` with `brew install socat`. Roland used version 1.8.1.3. Run
this command in a Terminal window and keep the window open:

```
socat TCP-LISTEN:14190,bind=127.0.0.1,fork OPENSSL:mail.thundermail.com:4190
```

The `socat` process listens only on `127.0.0.1`. By default it makes sure that the server
certificate is valid. After you finish, stop it with Ctrl+C.

### Patch the add-on

1. Clone the add-on into a new, empty folder.

   ```
   git clone https://github.com/remsrc/sieve.git \
     "$HOME/Library/Application Support/SieveBridge/sieve-addon-patched"
   ```

2. In `libs/libManageSieve/SieveAbstractClient.mjs`, change line 489 from
   `this.security = TLS_SECURITY_EXPLICIT;` to
   `this.security = TLS_SECURITY_NONE;`.

3. In `libs/libManageSieve/SieveClient.mjs`, change line 68 from
   `this.security = TLS_SECURITY_EXPLICIT;` to `this.security = 0;`. The value
   0 means no STARTTLS. The `connect()` method sets the value again at each
   connection, so the first change alone is not enough.

The file `patches/sieve-reloaded-no-starttls.patch` in this repository holds
both changes. It matches the add-on commit `3e28080`. Instead of steps 2 and 3,
run this command from the folder of this repository:

```
git -C "$HOME/Library/Application Support/SieveBridge/sieve-addon-patched" \
  apply "$PWD/patches/sieve-reloaded-no-starttls.patch"
```

### Load the patched add-on

1. In Thunderbird, open Add-ons and Themes. Disable or remove the installed
   Sieve Reloaded, because the patched copy has the same add-on ID. Your saved
   account configuration can be lost.
2. Click the gear icon, choose Debug Add-ons, and click Load Temporary Add-on.
3. In the file dialog, press Cmd+Shift+G and paste the full path, without
   `~`, because the dialog hides `~/Library`:

   ```
   /Users/<your user>/Library/Application Support/SieveBridge/sieve-addon-patched/manifest.json
   ```

4. Open **Sieve Message Filters** from the Tools menu in the menu bar.

A temporary add-on disappears at the next Thunderbird quit. Repeat steps 2 and 3
after each restart. After you change a file, click Reload next to the add-on
in Debug Add-ons.

## Connect to Thundermail

On the configuration tab of the account (named **Settings**), enter these values and save them.

- Server: `127.0.0.1`, port `14190`
- Username: the full email address of the account
- Password: the account password

## Logs

- Add-on log: open the configuration tab of the account and click
  **Debugging**.
- Add-on console: open Add-ons and Themes, Debug Add-ons, and click Inspect.
  Errors such as `BRIDGE_DISCONNECTED` show here.
- Bridge log: the bridge writes to stderr, and Thunderbird discards it. Quit
  Thunderbird and start it from Terminal with
  `/Applications/Thunderbird.app/Contents/MacOS/thunderbird` to see the log.

## Open the add-on page without the menu

If the Tools menu item does not show, run this in the Inspect console of the
add-on:

```
browser.tabs.create({url: browser.runtime.getURL("libs/managesieve.ui/accounts.html")})
```

## Errors and causes

| Message | Cause | Fix |
|---|---|---|
| Python.framework is damaged | Prebuilt bridge | Install from source |
| Native Messaging host disconnected | Bridge exits at start | Move the bridge out of `~/Documents` |
| Connection hangs | Bridge waits for a plain greeting | Use `socat` and port 14190 |
| Server does not support a secure connection. | Add-on demands STARTTLS | Use the patched add-on |

## Open questions

- Does the add-on save and activate a script on Thundermail through this path?
  Record the result with the tests in issue #7.
- Does a newer prebuilt bridge fix the signature problem? The release v1.0.1
  of 2026-08-02 was not tested.
- Nobody reported these problems in the `remsrc/sieve` or
  `remsrc/sieve-bridge-client` issue trackers on 2026-12-10. A request for an
  implicit TLS option in the account configuration can remove the `socat` step
  and the patch.
