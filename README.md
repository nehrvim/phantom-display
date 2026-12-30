# phantom-display

An **add-on for [Sunshine](https://app.lizardbyte.dev/Sunshine) game streaming**
on **KDE Plasma 6 (Wayland)**. It gives Sunshine a headless virtual monitor, so
you can stream your desktop with [Moonlight](https://moonlight-stream.org/)
**even when no physical monitor is connected or powered on**.

Sunshine does the streaming; `phantom-display` supplies and switches the display
it captures. It creates a real KWin output via the KDE screencast protocol and
also points Sunshine's own config at it — no HDMI dummy plug, no extra X/Wayland
server, and no Sunshine restart to change resolution.

## Why

A desktop that is normally used at a monitor is awkward to stream from:

- If the monitor is off, the GPU may not expose an output at all.
- If the monitor is switched to another PC's HDMI input, the desktop can end up
  on the wrong connector or at the wrong resolution.
- Restarting Sunshine to change displays drops the Moonlight connection.

`phantom-display` solves this by giving KWin a **persistent-in-session virtual
output** and toggling between that and the physical monitor. It then configures
Sunshine (`capture = kwin`, `output_name = Virtual-Sunshine`) so Sunshine
captures that output. Sunshine keeps running throughout, so an active Moonlight
session survives the switch.

## Requirements

- [Sunshine](https://app.lizardbyte.dev/Sunshine) (the streaming host this
  add-on configures) and [Moonlight](https://moonlight-stream.org/) on the
  client
- KDE Plasma 6 running on **Wayland** (KWin with `zkde_screencast_unstable_v1`)
- `kscreen-doctor` (Arch: `kscreen`, Fedora: `libkscreen`), `wayland`,
  `python3`
- Arch Linux or Fedora Linux (x86_64) using the included packages; the scripts
  work on any distro if installed by hand with `make install`

## Install

Install Sunshine from the official
[LizardByte website](https://app.lizardbyte.dev/Sunshine/). The Flatpak build
is not supported.

### Arch Linux

```bash
makepkg -si
```

### Fedora Linux and other distributions

Install the build dependencies (Fedora example):

```bash
sudo dnf install git gcc make pkgconf-pkg-config wayland-devel
```

Then build and install from the checkout:

```bash
make
sudo make install
```

`make install` preserves an existing `/etc/phantom-display.conf`.

Then grant KWin permission for the helper. The package installs
`/usr/share/applications/phantom-display.kwin.desktop`; KWin picks it up
automatically (log out and back in if you just installed it).

## Configuration

Configure your connectors in `/etc/phantom-display.conf` (or
`~/.config/phantom-display.conf`):

```ini
OUTPUT_NAME="Virtual-Sunshine"
PRIMARY_OUTPUTS=[DP-1, DP-2]
REFRESH_HZ=120
```

`PRIMARY_OUTPUTS` lists the connectors you drive while sitting at the desk, as
a bracketed list. **Every** connector in the list is disabled when you start
streaming and restored when you stop. A single-element list is the normal case;
add more if you use a multi-monitor desktop.

Find connector names with `kscreen-doctor --outputs`.

Any output **not** listed is ignored completely — the tool never enables,
disables or restores it. This is deliberate: it makes a TV on another seat, a
second GPU, or a display you have since unplugged irrelevant to this tool
rather than a failure mode.

A connector in `PRIMARY_OUTPUTS` that is currently absent is skipped, so
removing hardware does not break `stream` or `local`. The command only fails
when **none** of the configured outputs exists, since streaming would then
leave nothing to restore.

Accepted spellings, if you edit the file by hand:

| Form | Note |
| --- | --- |
| `PRIMARY_OUTPUTS=[DP-1, DP-2]` | preferred |
| `PRIMARY_OUTPUTS=[DP-1]` | single entry |
| `PRIMARY_OUTPUTS=(DP-1 DP-2)` | bash array |
| `PRIMARY_OUTPUTS="DP-1 DP-2"` | plain string, space or comma separated |
| `PHYSICAL_MONITOR="DP-1"` | pre-1.3 name, still honoured as a fallback |

An explicit empty list (`PRIMARY_OUTPUTS=[]`) is rejected rather than replaced
by a default, so a mistake is reported instead of silently managing an output
you did not choose.

Check the effective configuration and connector health at any time:

```bash
phantom-display status
```

```
Primary outputs:
  DP-1         connected enabled
  DP-2         connected disabled
Other outputs (ignored):
  HDMI-A-2
```

## One-time setup

Pin Sunshine to KWin capture of the virtual output. This restarts Sunshine once:

```bash
phantom-display setup
```

This writes `capture = kwin` and `output_name = Virtual-Sunshine` into
`sunshine.conf`.

Sunshine's KWin capture also needs the KWin Wayland socket in its service
environment. On zoidberg that socket is `wayland-1`; install the included
systemd user-service override so Sunshine retains it after future restarts:

```bash
mkdir -p ~/.config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d
install -m0644 /usr/share/doc/phantom-display/sunshine-wayland.override.conf \
  ~/.config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/override.conf
systemctl --user daemon-reload
```

After this, Sunshine re-enumerates outputs every time a stream starts, so
switching displays never requires a restart and never drops a session.

## Usage

```bash
phantom-display stream            # virtual monitor at 1440p@120
phantom-display stream 1080p      # 1920x1080@120
phantom-display stream 4k         # 3840x2160@60 (capped; see below)
phantom-display local             # back to the physical monitor
phantom-display status            # current mode, outputs, Sunshine state
```

`stream` disables every connector in `PRIMARY_OUTPUTS`, so the session runs
purely on the virtual output. `local` re-enables each of them at its preferred
mode and removes the virtual output. Outputs not listed are never touched.

## Sunshine integration

`phantom-display` wraps the Sunshine host: it prepares the display Sunshine
captures, and it never restarts Sunshine, so a live Moonlight session survives
every switch. The one-time `setup` command wires Sunshine to the virtual output.

Because no restart is involved, `stream`/`local` are safe as app `prep-cmd`
entries in `apps.json` — the standard way to make Sunshine select the right
display per game:

```json
{
  "apps": [
    {
      "name": "Desktop 1440p",
      "image-path": "desktop.png",
      "prep-cmd": [
        {
          "do": "phantom-display stream 1440p",
          "undo": "phantom-display local"
        }
      ]
    },
    {
      "name": "Desktop 4K",
      "image-path": "desktop.png",
      "prep-cmd": [
        {
          "do": "phantom-display stream 4k",
          "undo": "phantom-display local"
        }
      ]
    }
  ]
}
```

## How it works

```
phantom-display          bash CLI: switches KDE outputs, configures Sunshine
phantom-display-headless C helper: asks KWin for a virtual output, then idles
```

The helper connects to the Wayland compositor, binds
`zkde_screencast_unstable_v1`, calls `stream_virtual_output_with_description()`,
and stays alive. KWin removes the virtual output when the process exits.
`phantom-display stream` starts the helper, registers a custom refresh mode on
the new output with `kscreen-doctor`, and disables the physical outputs
atomically.

Sunshine is pointed at this output by `phantom-display setup`, which writes
`capture = kwin` and `output_name = Virtual-Sunshine` into `sunshine.conf`.
Sunshine re-enumerates outputs at every stream start and captures the virtual
one whenever it exists.

Virtual outputs only advertise the size they were created with, which is why the
script registers the requested refresh rate as a custom mode before selecting
it. **4K is capped at 60 Hz** (higher virtual refresh rates gain nothing for
streaming and cost bandwidth); 1080p and 1440p use `REFRESH_HZ` (default 120).

## Safety

- **State is verified, never assumed.** `kscreen-doctor` always exits 0 — even
  for an unknown connector or a malformed argument (verified on Plasma 6). It
  reports failures only on stderr, so `if ! kscreen-doctor …; then` silently
  accepts a no-op. Every state change is therefore re-checked by reading the
  output state from `kscreen-doctor --json`, and a "not found" reply is treated
  as a failure.
- Physical outputs are only disabled after the virtual output is **confirmed
  enabled**, so the session is never left without any output.
- `local` verifies afterwards that at least one primary output actually came up,
  rather than reporting success while enabling nothing.
- A connector in `PRIMARY_OUTPUTS` that is absent is skipped, so unplugging or
  removing a display never breaks a switch. Only a list where **none** of the
  outputs exists is fatal.
- Error paths re-enable every primary output on a best-effort basis, so a failed
  switch cannot leave the machine headless.
- The optional `TV` connector is skipped silently when absent, which makes
  removing a display from the session harmless.
- A `flock` guard prevents concurrent mode changes.
- Helper cleanup matches `argv[0]` exactly and never kills the calling shell.

### Virtual vs physical outputs in `kscreen-doctor`

Worth knowing when debugging or extending this tool: the two output kinds
report differently in `kscreen-doctor --json`.

| Field | Physical output | Virtual output |
| --- | --- | --- |
| `enabled` | `true` / `false` | **`null`** (key present, no meaning) |
| `geometry` | present | **absent** |
| `size`, `currentModeId`, `priority` | present | present |

So `enabled` alone cannot tell you whether a virtual output is live. The code
treats a virtual output with a non-zero `size` and a real `currentModeId` as
enabled. A freshly created virtual output reports `enabled: null` until it is
given a mode, which is precisely the state that must *not* be mistaken for
"enabled".

## Troubleshooting

**`KWin screencast protocol unavailable or not permitted`** The permission
desktop file is missing or not yet picked up. Ensure
`/usr/share/applications/phantom-display.kwin.desktop` exists and matches
`Exec=/usr/bin/phantom-display-headless`, then log out and back in.

**`the virtual output did not appear in KWin`** Check
`$XDG_RUNTIME_DIR/phantom-display-helper.log`. Confirm you are in a Plasma
Wayland session (`echo $XDG_SESSION_TYPE` should print `wayland`).

**`none of the configured primary outputs ... is present`** No connector in
`PRIMARY_OUTPUTS` exists in this KWin session — wrong names, all unplugged, or
the displays belong to another seat. Verify with `kscreen-doctor --outputs` and
compare with `phantom-display status`, which lists each configured output's
state and the ignored ones separately.

**`the virtual output exists but is not enabled`** The helper created the output
but KWin did not give it a mode. Check
`$XDG_RUNTIME_DIR/phantom-display-helper.log`; the physical outputs are left
untouched and the session stays usable.

**`could not enable DP-1` / `did not come up`** The connector name in
`/etc/phantom-display.conf` is wrong or the monitor is unplugged. Verify with
`kscreen-doctor --outputs`.

**A mode change seems to succeed but nothing changed** `kscreen-doctor` exits 0
even when it ignores a request. Check the reported connector states in
`phantom-display status` rather than trusting the exit code.

**Streams fall back to the physical monitor** Sunshine logs
`Previous active display [Virtual-Sunshine] is no longer present` when no
virtual output exists at stream start. Make sure the `do` prep-command runs
before the stream begins — `phantom-display stream` is the first thing to
execute.

## License

MIT
