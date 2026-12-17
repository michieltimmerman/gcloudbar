# GcloudBar

A macOS menu bar item that keeps your `gcloud` CLI login from lapsing.

Organisations on Google Workspace can turn on **Google Cloud session control**.
It makes gcloud's refresh token stop working a fixed time after your last
interactive login. The admin picks the length; 16 hours is common. After that
every command fails with:

```
Reauthentication failed. cannot prompt during non-interactive execution.
```

The login itself can't be automated, since the browser + 2FA step is the point of
the policy. GcloudBar works out when your session will lapse and opens the login
for you shortly before. All you do is approve it in the browser.

**[Download the latest release](../../releases/latest)**: macOS 14+, Apple
silicon and Intel.

<img src="docs/settings.png" alt="GcloudBar Settings window" width="480">

## Requirements

- macOS 14 or later
- Xcode or the Command Line Tools (Swift 5.9+) to build
- The [Google Cloud CLI](https://cloud.google.com/sdk/docs/install). GcloudBar
  looks in these places:
  - `~/google-cloud-sdk`
  - Homebrew, both `/opt/homebrew` and `/usr/local`
  - mise and asdf installs

  Point it elsewhere with `GCLOUDBAR_GCLOUD`.
- A Python ≥ 3.10 that gcloud can load with. Finding it is automatic, see
  [Finding gcloud and Python](#finding-gcloud-and-python).
- Optional: [mise](https://mise.jdx.dev) for the task shortcuts below.

## Install

### Download

1. Download **GcloudBar.zip** from the [latest release](../../releases/latest).
   It's a universal build that runs on both Apple silicon and Intel.
2. Unzip it and move **GcloudBar.app** to `/Applications` (or `~/Applications`).
3. Open it. If the release notes say the build isn't notarized, macOS refuses
   the first launch. Go to **System Settings → Privacy & Security**, click
   **Open Anyway** once, or run:
   ```sh
   xattr -dr com.apple.quarantine /Applications/GcloudBar.app
   ```
4. Turn on **Launch at login** in its menu. This only works while the app is in
   an Applications folder.

### Build from source

```sh
git clone https://github.com/michieltimmerman/gcloudbar.git && cd gcloudbar
packaging/build.sh                 # or: mise run build
open ~/Applications/GcloudBar.app
```

`build.sh` installs into `~/Applications`. If your keychain has an Apple
Development or Developer ID identity it signs with that, otherwise ad-hoc; both
run fine when built locally.

## What the menu shows

| Title      | Meaning                                                      |
|------------|--------------------------------------------------------------|
| `🔑 9h12m` | session works; estimated time left                           |
| `🔑`       | session works; no lapse seen yet, so nothing to predict      |
| `⚠️ 12m`   | inside the notice window (Settings → Notify before the lapse) |
| `🔑 ~`     | past the estimate, but a check still got a token             |
| `🔒`       | lapsed or revoked: needs a browser login                     |
| `⏳`       | a login is open in your browser                              |
| `🔑 ?`     | gcloud not found, or the last check failed (offline, or gcloud couldn't start) |

The menu shows your account, the session status, what has been learned and the
last check. Its items are **Log in now** (or **Cancel login**), **Check now**,
**Settings…** (⌘,) and **Quit**, plus **GcloudBar X is available…** when the
update check found a newer release, and a warning line when the
[compatibility check](#relying-on-gcloud-internals) found a problem. One line
says when notifications can't arrive as they should (see
[Notifications and logging in](#notifications-and-logging-in)):
- **Notifications are off for GcloudBar — open System Settings…** while macOS
  has them switched off;
- **Notifications for GcloudBar aren't allowed yet — open System Settings…**
  while macOS has no answer on record;
- **macOS refuses GcloudBar's notifications here: plain banners, no click to log
  in** where macOS 27 or newer refuses the native route.

## Settings

**General** tab:
- **Notify before the lapse:** when 5–25% of the session is left; 10% by
  default (about 1h36m of a 16h session).
- **Session length until learned:** the guess used until a lapse has been seen.
- **Forget:** clears what has been learned, for example after the policy changed.
- **Lapse detection:** **When gcloud is used** (on by default), **On a schedule**
  (off, or every 5 minutes to every hour; 10 minutes by default) and **When you
  log in to, unlock or wake the Mac** (on by default).
- **Open login pages in:** any installed browser, or the default browser.
- **Also renew Application Default Credentials.**
- **Check for updates**, with **Check now**: once a day GcloudBar asks GitHub
  for the latest release. A newer version is announced once, in a notification
  and in the menu; clicking either opens its release page. Nothing is downloaded
  or installed. A check that failed (offline at login, say) is tried again after
  an hour, not the next day.
- **Launch at login.**

**gcloud** tab:
- **Compatibility**, with a **Check now** button: whether your gcloud still has
  everything GcloudBar relies on (see
  [Relying on gcloud internals](#relying-on-gcloud-internals)).
- The detected gcloud, Python, account and config folder. You can override each
  path with **Choose…**, or set it back to **Automatic** with **Reset**.

### Command-line arguments

Every setting can also be given on the command line for a single run. An
argument wins over the environment and the Settings window, is shown there
greyed out ("Set by …
for this run"), and is never saved:

```sh
open -a GcloudBar --args --warn-ahead 20 --check-every off --login-browser default
~/Applications/GcloudBar.app/Contents/MacOS/GcloudBar --help
```

| Argument | Setting |
|---|---|
| `--warn-ahead PERCENT` | Notify before the lapse, 1–50, e.g. `10` |
| `--check-on-use on\|off` | Lapse detection: when gcloud is used |
| `--check-every DURATION\|off` | Lapse detection: on a schedule, e.g. `10m`, `1h` |
| `--check-on-unlock on\|off` | Lapse detection: when you log in to, unlock or wake the Mac |
| `--session-length DURATION` | Session length until learned, e.g. `16h` |
| `--login-browser ID\|default` | Open login pages in (a bundle id, or the default browser) |
| `--check-updates on\|off` | Check for updates |
| `--renew-adc on\|off` | Also renew Application Default Credentials |
| `--gcloud PATH`, `--python PATH`, `--gcloud-config DIR` | the gcloud tab's overrides |

Commands that print something and exit:
- `--status`: what GcloudBar sees, offline (exit 1 when no gcloud is found);
- `--notifications`: whether macOS lets this copy of GcloudBar notify you (exit
  1 when it doesn't, or doesn't answer within 10 seconds; exit 0 for a bare
  binary, which uses `osascript`);
- `--compat [SDK_DIR]`: the compatibility check;
- `--version` and `--help` (or `-h`).

## How expiry is worked out

gcloud stores no session deadline: a fresh login keeps no RAPT token, and the
policy length lives on Google's side. So **expiry = last login + session
length**.

- **Last login** comes from two places: the app's own logins, and a scan of
  gcloud's per-invocation logs (`<gcloud config dir>/logs/<day>/<time>.log`) for a
  completed `gcloud auth login` of the account being checked. So a plain
  `gcloud auth login` in a terminal counts too. `--brief` and `--no-activate`
  logins log no success line; for those, the next check notices that a lapsed
  session works again.
- **Per account:** switching gcloud's active account starts over, since a
  different account may have a different policy.
- **Session length** starts at the menu's guess (16h by default). A check runs `gcloud auth print-access-token --scopes=…`. The hidden `--scopes`
  flag forces a real refresh without touching gcloud's token cache, and the token
  printed on stdout is discarded unread. Checks run when gcloud is used, on the
  schedule, and when you log in to, unlock or wake the Mac (see below). Each check narrows the real length:
  "still worked at age A" and "lapsed by age B". The estimate is the menu value
  clamped into [A, B].
- **No policy, no predictions.** Without session control a refresh token never
  lapses. So GcloudBar predicts nothing until it has seen one real lapse. Until
  then it only reacts when the session actually lapses, and never prompts early.

## Notifications and logging in

GcloudBar never opens the browser by itself. It notifies, and clicking the
notification runs `gcloud auth login --force <account> --no-activate`:

- **Before the lapse**, once the configured share of the session is left
  (Settings → **Notify before the lapse**, 10% by default): "gcloud login lapses
  in 1h36m", with the expected time. Once per login.
- **When a check finds the session lapsed** (or the credentials revoked): "gcloud
  login lapsed". Once per lapse, and again (at most every 10 minutes) when gcloud
  is used while it is still lapsed.
- **After a login**: "gcloud login renewed", with when the new session lapses.
  Clicking it opens Settings.
- A login that fails or that nobody approves says so; click it to try again.

**Log in now** in the menu does the same as clicking a notification.

A newer release and a compatibility problem are announced once per version.
They count as announced only once they were posted: with notifications off, they
come at the first check after they are on again.

**No banners?** macOS asks once whether GcloudBar may notify you, in a banner
that is easy to miss. While notifications are off for GcloudBar it posts
nothing, and its menu shows **Notifications are off for GcloudBar — open System
Settings…**, which takes you to the switch (**Allow notifications**). It notices
the change within half a minute, without a restart. A lapse or heads-up that is
still due is then announced on the next tick.
`GcloudBar --notifications` prints what macOS has on record.

How a banner is delivered:

- `UNUserNotificationCenter`, with the usual permission prompt, whenever macOS
  allows it. That depends on where the app lives, not on how it's signed:
  ad-hoc releases and local builds get it from a normal folder such as
  Applications alike.
  Anything due while the prompt is still up is held and delivered once you
  answer, unless it was held over 5 minutes ("lapses in 5m" would no longer be
  true). If macOS comes back with no answer on record, GcloudBar keeps holding
  them, the menu shows **Notifications for GcloudBar aren't allowed yet — open
  System Settings…**, and it reads the settings again every half minute.
  Decline the prompt, or switch GcloudBar off in System Settings, and it posts
  nothing.
- Where macOS refuses that route (seen for an app under `/private/tmp`),
  GcloudBar posts through the deprecated `NSUserNotificationCenter` up to
  macOS 26, which asks for no permission and still shows the banner as
  GcloudBar. macOS 27 denies that center to an app that has asked for
  the new one, so from macOS 27 these banners go through `osascript`: plain, and
  a click doesn't log you in. The menu says so; use **Log in now** instead.
- A bare `swift run` binary has no app bundle for either, and uses `osascript`.

**Lapse detection on use.** Every gcloud run writes a log under
`<gcloud config dir>/logs/`, naming its command. GcloudBar watches that folder,
so it sees gcloud used from a terminal, by kubectl's `gke-gcloud-auth-plugin`
or by an agent, without a wrapper. Local-only commands (`config get`, `auth
list`, …), logins and GcloudBar's own checks don't count, and a check runs at most
once a minute. Tools that use Application Default Credentials without calling
gcloud (Terraform, client libraries) leave no log, so the schedule still matters
for them.

- The login page opens in **Google Chrome** when it's installed, and in your
  default browser otherwise (menu: **Open logins in Google Chrome**). gcloud
  opens its page through Python's `webbrowser`, so GcloudBar sets `$BROWSER` to
  itself and passes the URL to `open -b com.google.Chrome`. That avoids
  Python's AppleScript route, which would trigger a macOS Automation prompt.
- A lapse that happens overnight is announced when you unlock in the morning.
  After a wake, scheduled checks and the heads-up wait 10 seconds for the
  network. A timer tick that comes late means the Mac slept, and gets the same
  wait.
- A login nobody approves is stopped after 5 minutes. A gcloud call that runs
  past its time limit gets SIGTERM, and SIGKILL 2 seconds later if it is still
  running.
- No check runs while a login is open. Quitting GcloudBar ends every gcloud call
  it has running, an open login included.
- If checks keep failing (offline, gcloud broken), you get one notification
  saying why, once at least three checks in a row and 15 minutes have passed
  without an answer. A few failures right after a wake say nothing.
- If gcloud's Python disappears, for example after a mise or pyenv upgrade, it
  finds another by itself. If gcloud itself can't start (its folder is gone
  after a mise or Homebrew upgrade), the check says so instead of "offline", and
  GcloudBar looks for gcloud again, at most once a minute while it stays that
  way.

**Also renew Application Default Credentials** runs `gcloud auth application-default login` after the gcloud
login. That is a second browser approval, because Application Default
Credentials are a separate OAuth client with their own session. If your ADC file
impersonates a service account, the renewal keeps it, including any delegation
chain.

## With service-account impersonation (e.g. AI agents)

A common setup lets an AI coding agent use gcloud only as a dedicated service
account, while you keep using your own account. Scope the impersonation to the
agent's environment rather than to gcloud's config:

- **Do:** set it in the agent's environment only, e.g. Claude Code's
  `settings.json` → `"env"`:
  ```sh
  CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT=agent@project.iam.gserviceaccount.com
  GOOGLE_IMPERSONATE_SERVICE_ACCOUNT=agent@project.iam.gserviceaccount.com   # Terraform
  ```
  Both are standard, documented variables:
  - **gcloud** reads any property from `CLOUDSDK_<SECTION>_<PROPERTY>`.
  - **The Terraform Google provider** reads `GOOGLE_IMPERSONATE_SERVICE_ACCOUNT`
    for its `impersonate_service_account`.
- **Don't:** `gcloud config set auth/impersonate_service_account …` impersonates
  in *every* shell, yours included.

Impersonation uses your user login as its source credential, so keeping that
login alive keeps the agent working too. GcloudBar leaves the setup alone:

- **Checks** run as you, with impersonation switched off for that one call
  (`CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT=""`). Otherwise gcloud would ignore
  `--scopes` and answer from its token cache, up to an hour late.
- **Logins** use `--no-activate`, so no gcloud configuration is rewritten. The
  one exception is when gcloud has no account configured at all: then the login
  sets the account you pick, as `gcloud auth login` normally does.
- **ADC:** `--update-adc` is never used, because it would replace an impersonated
  ADC with plain user credentials.

## Privacy

GcloudBar only runs gcloud, which talks to Google. It sends nothing anywhere else
and has no telemetry. Its own gcloud calls also run with gcloud's usage
reporting and update check turned off; your gcloud settings stay as they are. It
reads:

- gcloud's local log files (the first 4 KB of each, more for `auth login` logs);
- your ADC file, of which only the impersonation entries are used;
- its own state file (`~/Library/Application Support/GcloudBar/state.json`).

Access tokens are never read: the check's stdout goes to `/dev/null`.

## Finding gcloud and Python

GUI apps don't inherit your shell environment, and gcloud refuses macOS's own
Python 3.9. GcloudBar doesn't source your shell rc files to find
`CLOUDSDK_PYTHON`, since they can be slow or prompt for an SSH passphrase.
Instead it tries Pythons until a local `gcloud config get account` loads, in this
order:

1. the Python chosen in Settings, or `CLOUDSDK_PYTHON` (see [Configuration](#configuration))
2. the one that worked last time
3. gcloud's own pick
4. every Python ≥ 3.10 from mise, pyenv, asdf, Homebrew or python.org, newest first

The winner is remembered. `GcloudBar --status` prints what it finds without
contacting anything: the only gcloud it runs is a local `config get account`.

gcloud itself is looked for in these places, unless you chose one in Settings:
- `~/google-cloud-sdk`
- Homebrew (both prefixes)
- MacPorts
- Nix
- mise and asdf installs

If gcloud isn't found, the app looks again every half minute. A gcloud that
can't start is looked for again at most once a minute. A change to the gcloud,
Python or config-folder override made while a search is running gets one more
search right after it.

## Configuration

Everything is set in the **Settings** window, or for one run with
[command-line arguments](#command-line-arguments). The path overrides and the
login browser are stored in the app's defaults under these keys. You can also
script them with `defaults write com.michieltimmerman.gcloudbar KEY value`. An
environment variable of the same name overrides them too; tests use that.
Precedence: argument, then environment, then Settings.

| Key | Settings field |
|---|---|
| `GCLOUDBAR_GCLOUD` | gcloud |
| `CLOUDSDK_PYTHON` | Python for gcloud (vetted like any other candidate) |
| `CLOUDSDK_CONFIG` | gcloud config folder (logs, ADC), as for gcloud itself |
| `GCLOUDBAR_LOGIN_BROWSER` | Open login pages in. Any bundle id works, e.g. `com.google.Chrome.beta`. |

Environment only (development and tests):

| Variable | Effect |
|---|---|
| `GCLOUDBAR_STATE` | state file location |
| `GCLOUDBAR_DEBUG=1` | one line per event on stderr: `toolchain`, `python` (each candidate), `gcloud` (each call, then `-> exit`), `probe:`, `gcloud used:`, `usage:`, `login found in gcloud logs:`, `account changed to`, `tick:`, `compat:`, `update check`, `notify:` (what is posted), `notifications:` (the route, and what is held, dropped or not posted), `deliver:`, `menu note:`, `click:`, `opening`, `inbox:`, `settings window:`, `error:` |
| `GCLOUDBAR_NO_BANNERS=1` | log each delivery as `deliver: <route>: <title>` (with `GCLOUDBAR_DEBUG`) instead of making it; macOS is not asked |
| `GCLOUDBAR_TIME_SCALE=N` | run every interval N× faster (tests) |
| `GCLOUDBAR_PROBE_SA` | run the check through this service account (`--impersonate-service-account`), for an agent testing the app |
| `GCLOUDBAR_TEST_NOTIFICATIONS=off\|refused\|native\|pending\|unanswered` | tests: stand in for macOS's answer about notifications |
| `GCLOUDBAR_TEST_INBOX=FILE` | tests: actions read from FILE each tick (`login`, `cancel`, `check`, `settings`, `settings gcloud`, `notification settings`, `click`, `unlock`, `check updates`, and `notifications <answer>`, which changes macOS's stand-in answer while the app runs) |
| `GCLOUDBAR_UPDATE_URL`, `GCLOUDBAR_OPEN_DRY_RUN=1` | tests: the release feed to check (a `file://` JSON works), and only log pages and login URLs instead of opening them |
| `GCLOUDBAR_BUNDLE_ID`, `CODESIGN_IDENTITY`, `VERSION`, `UNIVERSAL=1`, `SHARED=1` | build-time: bundle id, signing identity, version, universal binary; `SHARED=1` (dist, releases) refuses any identity but a Developer ID or ad-hoc |

## Development and tests

```sh
mise run app      # build into ~/Applications and (re)launch
mise run test     # build, then tests/e2e.sh (a few minutes)
mise run state    # what the app has learned
mise run demo     # the app on demo data (fake gcloud, demo@example.com), for screenshots
mise run dist     # dist/GcloudBar.zip: universal, ad-hoc unless CODESIGN_IDENTITY is set
mise run icon     # regenerate packaging/GcloudBar.icns (only when the design changes)
tests/real-smoke.sh [service-account]
```

- **`tests/e2e.sh`** runs the real app binary, menu bar item and all, against
  `tests/fake-gcloud` with every interval 120× faster (some scenarios faster
  still). It covers:
  - picking up terminal logins;
  - renewing and warning;
  - abandoned, cancelled and retried logins;
  - ADC renewal;
  - offline and revoked states, including the notice when checks keep failing
    (not for a few failures in a row, as after a wake);
  - Python discovery, and recovery when the Python or gcloud itself disappears
    mid-run;
  - account switching, no checks during a login, quitting stopping a login;
  - the Chrome hand-off and the Settings window;
  - the update check, including the retry within the hour after a failure;
  - the notification routes: switched off in System Settings (nothing posted,
    the menu line, on again while running), no answer yet (held, then delivered
    or dropped as stale), refused by macOS, and allowed;
  - the `--scopes` fallback and a reworded lapse error;
  - command-line arguments (`-h`, `--notifications`), and the compatibility
    check (CLI, at launch and daily);
  - the agent impersonation guarantees above.

  It never touches your gcloud config.
- **`tests/real-smoke.sh`** runs the installed app once against your real gcloud,
  with its own state file and banners off. It diffs your gcloud config dir
  before and after: hashes of the config files, and only mtime and size of the
  credential files, which are never opened. It exits non-zero unless the check
  got a real answer from Google and nothing outside the token cache changed.

## Releasing

Releases are cut from a clean, pushed `main`. Both tasks first run the build
and the end-to-end suite.

```sh
mise run release 1.2.0         # tag v1.2.0 and push it; GitHub Actions builds and publishes
mise run release-local 1.2.0   # build here and publish with gh (no Actions)
```

The scripts, `release-secrets.sh` included, use the remote whose URL contains
github.com, whatever its name, or `REMOTE=<name>` (`release-secrets.sh` also
takes `REPO=owner/name`).

- **`release`** triggers `.github/workflows/release.yml`. On macOS runners it
  builds a universal app and attaches `GcloudBar.zip` and a SHA-256 checksum to
  the release. The fixed file name keeps `releases/latest/download/GcloudBar.zip`
  a stable link.
- **Signing and notarization:** the build is signed with a Developer ID and
  notarized, so it opens without the Gatekeeper step, when the repository has
  these secrets:
  - `MACOS_CERTIFICATE_P12`, `MACOS_CERTIFICATE_PASSWORD`, `MACOS_SIGNING_IDENTITY`
  - `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD`

  Without them, the build is ad-hoc signed and the release notes explain the
  "Open Anyway" step. To set them up:
  1. Join the Apple Developer Program.
  2. Create a **Developer ID Application** certificate (Xcode → Settings →
     Accounts → Manage Certificates).
  3. Export it from Keychain Access as a `.p12` with a password.
  4. Create an app-specific password at account.apple.com.
  5. Run `mise run release-secrets`. It asks for each value and passes it
     straight to `gh secret set`, without writing anything to disk.
- **`release-local`** signs with a Developer ID from your keychain if you have
  one, and ad-hoc otherwise. It never uses an Apple Development certificate,
  because that would put your personal Apple ID in every download.
- **CI:** `.github/workflows/ci.yml` builds a universal app, runs its
  `--version` and `--help`, its `--status` against `tests/fake-gcloud`, and the
  end-to-end suite on every push and pull request to `main`. Standard
  macOS runners are free for public repositories.

## Relying on gcloud internals

Some of what GcloudBar uses isn't a public gcloud contract. None of it is a
single point of failure, and a weekly check catches changes early:

| Relies on | If gcloud changes it |
|---|---|
| hidden `--scopes` flag (refresh without touching the token cache) | falls back to the documented `config config-helper --force-auth-refresh`, which still forces a refresh |
| wording of the session-lapse error | recognised by six markers: message text, google-auth exception names, OAuth codes `invalid_rapt`/`rapt_required`. If all changed, the lapse reads as revoked: still renewed, just not learned from |
| log lines of a terminal `gcloud auth login` | such logins are then noticed by the next check instead (the session works again) |
| `exec "$CLOUDSDK_PYTHON"` in `bin/gcloud` (exit 127 when it's gone) | "gcloud failed to load" also triggers a new Python search |

**The app checks your installed gcloud for all of these.** gcloud ships as Python
source, so GcloudBar reads the few files these live in and reports which features
each one serves. The check runs:
- at launch, whenever gcloud is found again, and daily, so an upgrade under a
  running app is caught;
- from **Settings → gcloud → Check now**;
- as `GcloudBar --compat [SDK_DIR]` (`mise run compat` in the repo).

If something is missing, Settings lists it, the menu shows a warning line, and
you get one notification per gcloud version.

`.github/workflows/gcloud-compat.yml` runs the same `--compat` every Monday
against the newest Google Cloud CLI, so an incompatible gcloud release shows up
as a failed run for the maintainer before users notice. GitHub pauses scheduled
workflows in repositories without activity for 60 days; re-enable it on the
Actions tab if that happens.

## License

MIT — see [LICENSE](LICENSE).

Built by Michiel Timmerman, with [Claude Code](https://claude.com/claude-code)
as a pair programmer.
