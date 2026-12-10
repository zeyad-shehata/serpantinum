# Contributing to Serpantinum (Eng: Zeyad Shehata Edition)

Contributions, bug reports, distro improvements, and new Snap Zone layouts are very welcome!

## Guidelines
1. Keep all scripts and configs **100% portable** — never hardcode usernames, home paths, PCI addresses, or private IPs.
2. Validate shell scripts before opening a PR:
   ```bash
   bash -n install.sh update.sh uninstall.sh scripts/*.sh bin/*
   shellcheck install.sh update.sh uninstall.sh scripts/*.sh bin/*
   ```
3. Validate JSON configs:
   ```bash
   jq empty config/serpantinum/settings.json
   ```
4. If modifying C++ plugins (`plugins/hypr-minimize` or `plugins/hypr-snapzones`), test building with:
   ```bash
   make -C plugins clean all
   ```
5. Preserve upstream attribution to [ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum) and adhere to the AGPL-3.0 license.
