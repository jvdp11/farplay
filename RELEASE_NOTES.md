# Farplay 0.2.0

**Home screen**

- **A menu on the PS button.** The home screen dims and Settings, Rest Mode
  for the selected console and Quit come up as round buttons, as on the
  console. The top of the home screen keeps only the controller, the PSN
  account and the clock; adding a console by address and refreshing the
  consoles from PSN moved into the settings.
- **First start.** One page walks through signing in, registering a console
  and playing, in place of the reminder dialogs.
- **Rest mode and wake from the home screen**, without starting a stream.
  Waking says so with a spinner until the console answers, and the console
  stays listed while it starts instead of dropping off and coming back.
- **What the console is playing.** A console that is on shows the cover of
  the game it is running on its tile.
- **The console's light strip glows** and a streak of light runs along it:
  brisk while the console is on, slow in rest mode.
- **Controller in the header** as an icon with its battery, a bolt while it
  charges, and a flyout with connection and power. Bluetooth is told apart
  from USB even on a charger.
- **Navigation feedback.** A soft tick and a pulse on the controller while
  moving through the menus; it can be turned off in the settings.
- With a controller connected, Back buttons and Close hints stay out of the
  way: circle goes back, as on the console.

**During play**

- **A new stream menu.** The picture sinks into the dark and a dock of round
  buttons comes up: volume, microphone, screen fit, picture quality, display,
  windowed or fullscreen, end session. Choices open as a card above their
  button. The Display, Renderer and Color Mapping panels wear the same style
  and return to the menu when closed.
- **Windowed mode.** The stream switches between fullscreen and a window
  from the menu.
- **Connecting.** The waiting screens tick off what is happening: waking,
  reaching the console, signing in, testing the connection, starting the
  stream.
- **Errors in plain words.** A failed session says what happened and what to
  try, and stays on screen until dismissed.
- **Unstable connection** shows as a small notice, only while packets are
  being lost.
- **The screen stays on while you play.** For the whole of a session, with
  or without input, Farplay asks the system not to start the screensaver,
  dim or lock: the idle-inhibit protocol on Wayland, the ScreenSaver and
  GNOME session services and logind over D-Bus, SetThreadExecutionState on
  Windows and a power assertion on macOS. The Wayland path is the one that
  has been run; the Windows and macOS ones have not been built.
- **Smoother stream.** A larger network receive buffer, frames shown as
  soon as they are decoded in direct mapping, and one render per scene
  change.

**Settings**

- **Quality presets.** Best picture, Balanced and Lowest delay set
  resolution, bitrate, codec and renderer together; the individual
  settings stay underneath as fine-tuning.
- **Search**, a dot on every setting changed from its default, and Reset
  This Section.
- The remaining stock-looking dialogs (renderer fine-tuning, controller
  mapping, PSN sign-in, profile, PIN) share the interface's style.

**Fixes**

- The app could end without a word when a console that had just woken
  closed a connection; the write now fails and the session ends the
  ordinary way.
- A switch toggled with the controller's confirm button now saves its
  setting.
- The PSN name and picture are fetched at sign-in, not at the next start.
- The home selection no longer jumps to the first console when anything
  about a console changes.
- A held controller button no longer repeats, except the directions.

**Removed**

- The Steam shortcut button, dialog and reminder.

# Farplay 0.1.0

The first release of Farplay, a fork of chiaki-ng 1.10.1 (plus upstream's
changes up to 43728af2). Developed and tested on Linux with Wayland
(Omarchy: Arch and Hyprland, NVIDIA, Vulkan renderer).

## Interface

- **Home screen.** Consoles sit in a horizontal row as lit tiles; the
  selected one is raised, glows and floats. Its name, status ("On and
  ready", "In rest mode", "Ready to register, no code needed") and details
  cross-fade underneath, with the actions for it and a line on what to do
  next. An empty list explains, in three steps, what a console needs to
  show up.
- **Controller navigation.** The D-pad moves a focus between the top menu,
  the row of consoles and the selected console's actions. Cross selects,
  circle steps back and, from the consoles, asks to quit. The settings open
  on a list of sections down the side; right steps into a section, left
  goes back, L1 and R1 switch sections.
- **Keyboard.** Every controller-only action has a key: W wake, Delete
  delete or hide, P console PIN, S settings, L remind later. Hints show the
  keyboard key, or the controller's button while one is connected.
- **Animated backdrop.** A fragment shader draws slow glows and ribbons of
  light in the theme's colours, dithered so gradients stay smooth, with
  motes rising through it. It stops while a stream is showing.
- **Settings.** Sections with a heading and summary, labels in plain
  language, the default beside every setting, and a help line for the
  setting in focus or under the pointer. Face buttons are called Circle,
  Square and Triangle. Registered and hidden consoles are cards. The
  keyboard mapping and the controller mapping draw each button.
- **Controls.** Pill buttons that turn solid in focus, switches instead of
  tick boxes, flat dropdowns that open under the field, and sliders, text
  fields, radio buttons, spinners, scroll bars and progress bars drawn in
  the same style.
- **Stream menu.** A floating panel with the connection and its statistics
  on top and a row of pills below.
- **Dialogs and pages.** Each form says what it is for and where to find
  what it asks for; its action sits under the form. Dialogs pop out of a
  dimmed screen. Waiting screens centre on a spinner and draw the button
  that cancels.
- **Scale.** Everything is sized from the window, for a desk monitor and a
  television alike.
- **Name and logo.** The app is Farplay, with its own icon, launcher entry
  and About screen crediting chiaki-ng and Chiaki.

## Theme

- **Omarchy adaptive theming.** The interface reads the current Omarchy
  theme (`~/.local/state/omarchy/current/theme/colors.toml`): background,
  foreground, accent and the named colours, light or dark, and follows a
  theme switch live. Without Omarchy it uses a dark fallback palette.

## PlayStation Network

- **Profile name and picture.** After signing in, Farplay asks PSN for the
  account's online ID and avatar and shows them in the header and in the
  PlayStation Network settings. Streamer Mode hides both.
- **Registration.** When signed in, the register screen shows the account
  by name instead of the raw account ID, and the texts say what signing in
  does: registering a discovered console without a code, and playing away
  from home.

## Finding consoles

- **Through a firewall.** A firewall that only admits replies to packets
  sent straight to a host drops a console's answer to the broadcast search.
  Farplay also asks hosts directly: known consoles on every ping, the
  machine's ARP neighbours every ten seconds, and the addresses of the
  local network in small batches on a schedule that backs off. Only real
  network interfaces are used, with their actual netmask.
- An unresolvable manual host name is retried with a growing delay instead
  of on every ping.

## Connection and quality

- **Automatic Quality** (off by default). After the connection test at the
  start of a session it may lower bitrate and resolution for a slow link or
  a small packet size, never raise them, and it learns a per-console limit
  from sessions with lasting packet loss.
- **Report Lasting Packet Loss In Full** (off by default). Sustained loss
  is reported to the console uncapped; short bursts stay capped.
- **Network health.** The stream menu shows the measured delay and the
  stream's resolution, and warns when a local console is reached through a
  slow route, such as a VPN that carries local traffic.
- The packet-size test waits at least 25 ms for an answer; it gave up after
  five round trips, which on a fast network is too soon.
- A refused connection is retried once a second for twenty seconds; it was
  retried every 6 ms. Only a failed session request is retried.

## Reliability and performance

- The hardware decoder check, which opens a CUDA device, runs once per
  start instead of on every connect and every time the settings open.
- Idle is inhibited through logind while the controller is in use where
  there is no screensaver service to notify, instead of logging an error
  on every movement. Inhibitors are released when their object goes.
- A failed retry reports the error instead of throwing out of a timer.
- A watchdog writes the stacks of the interface and render threads to
  `log/gui-stalls.log` when the interface is silent for half a second.
- Settings carry over: on first start the settings of chiaki-ng are copied
  to Farplay's own folder.

## Known limits

- Only Linux has been built and run. The Windows, macOS, Android and Switch
  builds of chiaki-ng are untested with these changes, and upstream's
  packaging and CI are not carried here.
- Automatic Quality's thresholds are rules of thumb. What the console does
  with uncapped loss reports has not been measured.
- The renderer fine-tuning dialogs and a few buttons still use the stock
  look.
- The interface can freeze briefly when a stream starts; the watchdog is
  there to find out why.
- Translations: the interface is English only.
