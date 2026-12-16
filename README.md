# OmniWM Mullion

An [OmniWM](https://github.com/OmniNull/OmniWM) shell style: a vertical Liquid Glass workspace bar in native macOS colours. See [styles/mullion](styles/mullion/README.md).

## Install

Mullion needs OmniWM 0.9.5 or later, which runs on Apple Silicon Macs with macOS 26 or later.

1. In OmniWM, open **Community** from the status menu, the command palette or **Settings > Styles & Widgets**.
2. Choose **Add from GitHub…**, paste `https://github.com/olujicz/omniwm-mullion` and click **Load**. Once Community lists **Mullion**, you can pick it there instead.
3. Install it and choose **Use Style**.

Then approve **Mullion helper** under **Settings > Network & Permissions > Programs**. Meeting links, device batteries and hiding the tiles your menu bar already shows need it. Without it the rest of the bar works, and an orb on the bar reminds you and opens the way there.

### Update or remove

When an update is out, **Mullion** in **Community** offers **Update**. The **Updates** button there narrows the list to packages with an update.

To remove Mullion, choose **Remove** on it in **Community**. If it is the style in use, OmniWM goes back to its default style. Recipes and tools you installed for Mullion stay until you remove them too.

## Optional dependencies

Mullion needs nothing besides OmniWM. Some extras need the matching device and one more tool: AirPods noise control, iPhone, iPad, Apple Watch and Logitech batteries, and brightness for monitors macOS can't dim. Shortcut hints while you hold Hyper need only the tool.

Open Control Center on the bar, then **Extras**, to see which are ready and copy the command for the rest. Or see [Optional dependencies](docs/optional-dependencies.md), with the steps for each.

## Documentation

- [Changelog](CHANGELOG.md)
- [Optional dependencies](docs/optional-dependencies.md)
- [How Mullion uses Dimmerly](docs/dimmerly.md)
- [Options](docs/options.md)
- [Batteries](docs/batteries.md)
- [AirPods noise control](docs/noise-control.md)
- [Music behind a video or call](docs/players.md)
- [Bar size per display](docs/bar-size.md)
- [Known issues](docs/known-issues.md)
- [OmniWM bugs to report](docs/upstream-bugs.md)
- [Credits](docs/credits.md)
- [Style overview and controls](styles/mullion/README.md)

## Develop

The style lives in `styles/mullion/`; `make install` installs that folder, and the OmniFlex recipes in `flex/` where Community would. The optional helper programs, `mullion-helper` and `mullion-helper-idevices`, live in `helper/` (Swift; see [helper/README.md](helper/README.md)) and are installed together with Homebrew.

`flex/mullion-airpods/` is an OmniFlex recipe with a Community entry of its own, once accepted there. It puts AirPods noise control in the sound panel (see [docs/noise-control.md](docs/noise-control.md)). Raise its `version` in `package.luau` to publish a change.

`flex/mullion-players/` is the same kind of recipe, listed as **Mullion Players**. It keeps Spotifast, Spotify or Music in reach after a video or call app took Now Playing (see [docs/players.md](docs/players.md)).

The tools `make check` and `make test` use (luau, luau-lsp, shellcheck, actionlint, swiftlint) are pinned in `mise.toml`, with checksums in `mise.lock`; `mise install` sets them up. The Makefile calls them by name, so run it through mise, or activate mise in your shell first:

```sh
mise exec -- make check test
```

```sh
make check      # type-check the style, OmniWM's widgets against the libs it replaces, and the Luau tests; the Flex recipe, Swift helper build, lint
make test       # unit tests: all of tests/ (zsh and Luau, needs luau) plus swift test for the helper
make community-check  # before a push: would OmniWM Community accept the last commit? Publishes nothing
make install    # check, back up the installed copy, then update ~/.config/omniwm/shell/mullion in place, and flex/ recipes in ~/.config/omniwm/flex
make uninstall  # switch to the default style if this one is in use, then move it to ~/.config/omniwm/shell/.backups/make-mullion-<date>, and the recipes to ~/.config/omniwm/flex/.backups
```

How the tests work, the fake OmniShell they load widgets with, and the rules for new tests: [tests/README.md](tests/README.md).

To check the meeting card on screen without a real meeting, `tools/scenario.sh alert` publishes one starting in 2 minutes and opens the card; `tools/scenario.sh clear` takes it away. After a change to the card or the Live widget, check by hand:

- the card opens with music playing and with nothing playing
- Join opens the call and pauses the music; Ignore closes the card and removes the meeting's tile
- a click outside closes the card, and the panel then shows Now Playing
- a click on the meeting tile opens its card, with Ignore, and Calendar for an event; a click on the media orb then shows Now Playing

CI runs the same checks against OmniWM's own sources at the commits listed under `matrix.omniwm` in `.github/workflows/check.yml`. Those are 0.9.5, the oldest release Mullion supports, and the newest release or canary it was tested with. Move the second one when you install a newer OmniWM. Mullion needs 0.9.5 or later (`minOmniWM` in `styles/mullion/style.luau`): it uses shell API added after 0.9.0, and Community installs packages with programs only from 0.9.5.

OmniWM runs the helper's `provider.zsh` only while it approves the script's exact contents (by its SHA-256, under `shellPermissions` in `~/.config/omniwm/settings.luau`). When an install changes the script, the helper stops until you approve it again in **Settings**, and `make install` says so. To carry your approval forward instead, run:

```sh
make install APPROVE=1
```

It shows how `provider.zsh` and every file it loads differ from the approved copy, and asks before it writes the new SHA-256. The approved copy comes from the install backups; when none holds it, you see the whole script. It needs a terminal to ask; without one it only tells you, as a plain `make install` does.

For automated updates, such as a script or a scheduled job, say so explicitly:

```sh
mise exec -- make install APPROVE=unattended
```

It approves without asking and prints the diff for the log. It refuses when no install backup holds the approved copy, so it never approves a script it cannot show the change for. Pruning keeps that backup for this reason.

Both only carry forward an approval you already gave from this install folder. The first approval, a denied helper, and a style installed from OmniWM's gallery are left to OmniWM. Only use `APPROVE=unattended` on a checkout you trust, since whatever `provider.zsh` it installs then runs with OmniWM's permissions.

`make install` puts each recipe in `flex/` into `~/.config/omniwm/flex/<name>/<version>/`, with an install receipt, and lists it in `flex/recipes.json`, on unless you turned it off. OmniWM runs it only once this Mac has reviewed that exact version. After a change, `make install` says so, and you choose **Review…** in **Community** on your copy, the entry named after the folder (`mullion-airpods` or `mullion-players`). Don't use the catalog's **Mullion AirPods** or **Mullion Players**: their **Replace…** would swap your copy for Community's. When nothing changed, `make install` writes nothing. It never touches a recipe installed from Community.

`make install` does not select the style. Choose it in **Settings > Styles & Widgets**, or run `omniwmctl shell profile mullion`.

## Versions

`version` in `styles/mullion/style.luau` follows [semantic versioning](https://semver.org); raising it offers gallery users an update. Pushing to `main` does not need a new version: changes collect there and go out together, only once they are worth an update:

- **Minor** (0.3.0): a batch of new features or visible changes. Before 1.0.0 a minor may also remove settings or widgets; the changelog lists what went.
- **Patch** (0.3.1): only a fix that cannot wait for the next batch.
- **Major** (1.0.0 and later): from 1.0.0 on, any change that breaks an existing setup.

Raising `version` on `main` is the release. Community publishes whatever `main` holds under a version it hasn't listed yet. It ignores tags, doesn't wait for CI, and never changes a published version. So raise it last:

1. Collect changes on `main` under the old version.
2. Wait for CI to pass, and check the changes on screen.
3. In one last commit, raise `version` and add the dated notes to [CHANGELOG.md](CHANGELOG.md).
4. Run `make community-check`. It runs Community's own checker on that commit and gives the reason for any rejection. Push only when it says `ok`.
5. Tag that commit `v<version>`.
6. Check that [Community's catalog](https://github.com/OmniNull/OmniWM-Community/tree/index) lists it; `skipped` in `index.json` gives the reason when it doesn't.

The recipes in `flex/` have versions of their own and publish the same way. `mullion-helper` is released separately, with a `helper-v<version>` tag.

## Licence

GPL-2.0-only. See [LICENSE](LICENSE).
