<p align="center"><img src="gui/res/farplay.svg" width="128" alt="Farplay logo"></p>

# Farplay

Play your PlayStation from another screen. Farplay is a Remote Play client
for PS5 and PS4 with a console-style interface made for a controller and a
big screen, and colours that follow your desktop theme.

It is a fork of [chiaki-ng](https://github.com/streetpea/chiaki-ng) by
Street Pea, which continues [Chiaki](https://git.sr.ht/~thestr4ng3r/chiaki)
by Florian Märkl. The connection, streaming and controller support are their
work. Farplay adds its own interface, discovery and network handling on top.
The upstream README is kept as [README.chiaki-ng.md](README.chiaki-ng.md).

<p align="center"><img src="docs/screenshots/home.jpg" alt="The home screen: two consoles in a row, the selected one raised with its status and actions underneath"></p>

| | |
|---|---|
| ![The menu on the PS button](docs/screenshots/ps-menu.jpg) | ![The stream menu with the picture quality card open](docs/screenshots/stream-menu.jpg) |
| The menu on the PS button | The stream menu, here over the home screen |
| ![Stream settings with quality presets](docs/screenshots/settings.jpg) | |
| Settings, with quality presets and search | |

The colours come from the desktop theme, so yours will look different.

Farplay is developed and tested on Linux with Wayland (Omarchy: Arch and
Hyprland). The other platforms chiaki-ng supports have not been built or
tried with these changes.

## What is different

**Interface**

- A home screen like a console's: your consoles in a row, the selected one
  raised and lit, its status and actions underneath, and a slow animated
  backdrop behind it all.
- Driven by the controller: the D-pad moves between the top menu, the
  consoles and their actions; the settings open on a list of sections you
  step into. The keyboard and mouse work throughout, and every action shows
  the key or button that triggers it.
- Settings in plain language, with a line of help for the setting in focus,
  defaults shown beside each one, and controller buttons drawn rather than
  named.
- A rebuilt stream menu, waiting screens, dialogs and controls in one visual
  style, sized to the window so they read from across the room.

**Theme**

- On [Omarchy](https://omarchy.org) the whole interface takes its colours
  from the current theme, light or dark, and changes with it live. Elsewhere
  it falls back to a dark palette.

**PlayStation Network**

- Shows who is signed in: your PSN name and profile picture, in the header
  and in the settings.
- Registering a console shows your account by name instead of its raw ID.

**Finding consoles and connecting**

- Consoles are found even when a firewall drops the replies to the broadcast
  search, by also asking hosts on the local network directly, sparingly and
  only on real network interfaces.
- Automatic Quality (off by default) lowers bitrate and resolution when the
  connection test at the start of a session shows a slow or constrained
  link, and remembers what a console's link could carry.
- The stream menu shows the measured delay to the console and warns when a
  local console is being reached through a slow route such as a VPN.
- Fixes: a refused connection was retried every 6 ms instead of once a
  second; the packet-size test gave up too early on fast networks; a session
  that could not succeed was retried anyway.

**Under the hood**

- The hardware decoder check runs once instead of on every connect.
- Idle is inhibited through logind where there is no screensaver service.
- A watchdog records where the interface thread is when it stops answering,
  in `log/gui-stalls.log`, to make freezes traceable.

See [RELEASE_NOTES.md](RELEASE_NOTES.md) for the full list.

## Building

On Arch:

```sh
sudo pacman -S --needed base-devel cmake ninja qt6-base qt6-declarative \
    qt6-svg qt6-shadertools qt6-webengine ffmpeg libplacebo sdl2 opus \
    openssl protobuf python-protobuf hidapi fftw speexdsp json-c miniupnpc curl
git clone --recurse-submodules https://github.com/jvdp11/farplay.git
cd farplay
make run
```

`make` on its own lists the everyday commands: `build`, `run`, `rebuild`,
`status`, `update`, `logs` and more. They wrap CMake and Ninja in `./build`;
to do it by hand:

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCHIAKI_ENABLE_TESTS=OFF -DCHIAKI_ENABLE_CLI=OFF \
    -DCHIAKI_USE_SYSTEM_CURL=ON -DCHIAKI_ENABLE_STEAMDECK_NATIVE=OFF \
    -DCHIAKI_ENABLE_STEAM_SHORTCUT=OFF
cmake --build build
./build/gui/farplay
```

To add it to the app launcher for your user:

```sh
cmake -DCMAKE_INSTALL_PREFIX=$HOME/.local -P build/gui/cmake_install.cmake
```

On first start Farplay copies the settings of an existing chiaki-ng
(`~/.config/Chiaki`) to `~/.config/Farplay`, so a sign-in and registered
consoles carry over. The originals are left alone.

## Licence

GNU Affero General Public License, version 3, with an OpenSSL exception;
see [COPYING](COPYING) and [LICENSES](LICENSES). You may use, change and
share Farplay; whoever you share it with must get the source under the same
terms.

## Disclaimer

Farplay is not affiliated with, endorsed or certified by Sony Interactive
Entertainment. PlayStation, PS5, PS4 and DualSense are their trademarks.
