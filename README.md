# Flightline

[![CI](https://github.com/pedroolivy/omarchy-flightline/actions/workflows/ci.yml/badge.svg)](https://github.com/pedroolivy/omarchy-flightline/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/pedroolivy/omarchy-flightline)](LICENSE)
[![Release](https://img.shields.io/github/v/release/pedroolivy/omarchy-flightline)](https://github.com/pedroolivy/omarchy-flightline/releases/latest)
[![Omarchy 4](https://img.shields.io/badge/Omarchy-4-7aa2f7)](https://omarchy.org)
[![Omarchy marketplace](https://img.shields.io/badge/Omarchy_marketplace-listed-9ece6a)](https://plugins.omarchy.org/plugin.html?id=io.github.pedroolivy.flightline)
[![Python 3.12+](https://img.shields.io/badge/Python-3.12%2B-3776AB?logo=python&logoColor=white)](https://www.python.org)
[![Conventional Commits](https://img.shields.io/badge/Conventional_Commits-1.0.0-fe5196?logo=conventionalcommits&logoColor=white)](https://www.conventionalcommits.org)

![Flightline: live air traffic on a GPU globe](preview.webp)

Live air traffic around you on a GPU globe, right in the Omarchy bar.

A small plane in the bar counts the aircraft flying near you, once you have
[chosen a location](#using-it). Click it and a globe opens in your theme's colours with every aircraft the community
receivers hear around you. Turn the globe to see another place: the traffic is
live up to 250 nautical miles (463 km) from the centre of the view, the most
that the free feeds answer.

## Features

- **Bar pill** with the aircraft near you; an emergency squawk nearby takes it over.
- **A real globe on the GPU:** relief, sea depth, borders, the live sun and
  city lights at night, in your theme's colours (dark, light or warm).
- **Smooth traffic:** positions are dead-reckoned on the GPU between updates,
  with trails and altitude shadows when you zoom in.
- **Aircraft card:** airline, type, route with an estimated landing time,
  altitude, speed and squawk, and the route drawn on the globe.
- **Find any flight** by callsign, flight number, registration or hex, and follow it.
- **Look up:** the sky above you, with aircraft, the Sun, the Moon and the planets.
- **Light:** nothing is drawn while nothing moves; the closed panel costs
  one small request a minute.

## Install

```bash
omarchy plugin add https://github.com/pedroolivy/omarchy-flightline.git --enable
```

The pill appears on the right of the bar. Click it, then **Set your location**:
Flightline uses no location until you choose one. To open the globe from a key, add to
`~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + ALT + P", "Flightline", "omarchy-shell shell toggle io.github.pedroolivy.flightline")
```

## Remove

```bash
omarchy plugin remove io.github.pedroolivy.flightline
```

This removes the plugin and its bar entry. The only other files live in
`$XDG_RUNTIME_DIR` (in memory) and are gone at logout.

## Using it

| Input | Action |
|-------|--------|
| Drag / scroll / double-click | Spin / zoom / zoom in |
| Click a plane | Details and route |
| `/` | Find a city or a flight |
| `F` | Follow the selected aircraft |
| `N` / `E` | Next aircraft / next emergency |
| `C` | Your location |
| `1` / `2` | Globe / Look up |
| `Esc` | Stop following → deselect → close |

**Location:** you choose where it comes from under "Set your location": a city,
the view on the globe, your Omarchy weather location, an estimate from your IP
address, or an experimental Wi-Fi lookup. "No location" takes the choice back.
Without one the pill shows no count, and Flightline sends nothing while its
panel is closed.

## Settings

```bash
omarchy bar set io.github.pedroolivy.flightline units aviation
```

| Key | Default | Meaning |
|-----|---------|---------|
| `nearbyRadiusNm` | `100` | Radius of the bar count, in nautical miles (5–250) |
| `units` | `auto` | `metric`, `imperial`, `aviation` or `auto` |
| `feedSource` | `auto` | `adsb.lol` or `adsb.fi` for everything, or `auto`: adsb.fi for the bar, which polls all day, and adsb.lol for the open panel, which hears more aircraft in some regions but answers only 500 requests a day. The other source takes over on failure |
| `showLabels`, `showGraticule`, `showNight`, `showLights`, `showRelief`, `showTrails`, `showStars` | `true` | Globe layers |

Scripting: `omarchy-shell flightline status | track <flight> | view <lat,lon,nm> | snapshot`.

## Data and privacy

Positions come from community ADS-B networks ([adsb.lol](https://adsb.lol)
and [adsb.fi](https://adsb.fi)), so coverage is thin in some regions. In the
table, "the feed" is adsb.fi while the panel is closed and adsb.lol while it is
open, unless you set `feedSource`. When one of the two fails, the other one gets
the same requests. Your location goes to none of them until you choose one:
before that, an open panel asks for the traffic at the centre of the globe,
which is 0° N, 0° E until you turn it.

| Service | What it gets | When |
|---------|--------------|------|
| The feed | The location you chose, to 2 decimals (about 1 km), and the bar radius | About once a minute while the panel is closed |
| The feed | The centre of the view, to 2 decimals, and its radius, 250 nautical miles at most. The view starts at the location you chose, and Look up always asks around it | About every 15 seconds while the panel is open, and when you move the globe |
| adsb.fi | The callsign, registration or hex | When you search for a flight |
| [adsbdb](https://www.adsbdb.com) | The callsigns of the aircraft you select and of the closest three in the panel's list, for their routes. The airline code of a flight number such as LA 3054 | While the panel is open |
| [Open-Meteo](https://open-meteo.com) | The text in the search box, also when it is a flight | While you type |
| Open-Meteo | The name of your Omarchy weather location | When you chose that location and it has a name but no coordinates |
| [wttr.in](https://wttr.in) | Only your IP address, to estimate where you are | When you chose "IP address", and at each start after that |
| [BeaconDB](https://beacondb.net) | The hardware addresses, signal strengths and frequencies of up to 40 Wi-Fi access points nearby. Network names are not sent, and networks named `…_nomap` or `…_optout` are left out. It is asked not to answer from your IP address | When you press the Wi-Fi button |

Every service also sees your IP address and the user agent
`Flightline/<version>`. Nothing is stored beyond your `shell.json` entry and
temporary files on tmpfs.

## Dependencies

All ship with Omarchy: `curl`, `jq`, `python3` (standard library), `timedatectl`
and, for the optional Wi-Fi lookup, `nmcli`. Shaders come prebuilt; nothing runs as root.

## Development

How it works, file formats and performance budgets:
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Tests:

```bash
node tests/model.test.mjs && node tests/sky.test.mjs
python3 -m unittest discover -s tests/feed       # FLIGHTLINE_FIXTURES=dir adds saved real answers
python3 -m unittest discover -s tests/repo       # manifest, shaders, assets, shipped files
tests/service/run.sh                             # the real Service.qml in Quickshell, with a fake curl
tests/shell/run.sh                               # the bar pill drawn by the installed Omarchy shell
WORLD_JSON=world.json tests/offscreen/run.sh     # GPU renders, offscreen
```

CI runs these on every push, the renders on Arch Linux's Qt with Mesa's
software renderer. The exception is `tests/shell/run.sh`: it needs an Omarchy
install, so CI only lints it.

## Credits

Aircraft: [adsb.lol](https://adsb.lol) ([ODbL](https://opendatacommons.org/licenses/odbl/1-0/))
and [adsb.fi](https://adsb.fi). Routes: [adsbdb](https://www.adsbdb.com), data by
David Taylor and Jim Mason. Map: Natural Earth. Relief: NOAA ETOPO1. Night
lights: NASA Black Marble. Sky: Jean Meeus' *Astronomical Algorithms*. Full
terms in [NOTICE.md](NOTICE.md).

## License

[MIT](LICENSE)
