# nix-config

ultsaza's home-manager flake. Manages user-space CLI tools and `programs.*`
modules across multiple machines (Linux + macOS) from a single Nix flake.

## Layout

```
flake.nix              # inputs, outputs, mkHome helper
modules/
  common.nix           # shared across every host: CLI packages, direnv, etc.
hosts/
  mini.nix             # Mini (Linux x86_64) — username/homeDirectory
  # asus.nix           # placeholder for ASUS Linux laptop
  # mac.nix            # placeholder for macOS
```

To add a new host:

1. Run `hostname` on the target machine.
2. Add `hosts/<hostname>.nix` with `home.username` / `home.homeDirectory`.
3. Add an entry under `homeConfigurations` in `flake.nix`.
4. On the target: `nix run home-manager/master -- switch --flake ~/nix-config#ultsaza@<hostname> -b backup`.

## Mini (NixOS)

Run `sudo nixos-rebuild switch --flake ~/nix-config#Mini` to apply the
current configuration. To update all inputs first, run `nix flake update`
in `~/nix-config`.

## Hermes Agent and Desktop on Mini (NixOS)

Home Manager installs the CLI and Desktop client as part of
`nixosConfigurations.Mini`. To try the CLI before switching, run
`nix run .#hermes-agent -- --version` in this checkout. After switching,
run `hermes setup` once to choose a model provider for the CLI, then
start the terminal UI with `hermes --tui`.

Launch **Hermes** or run `hermes-desktop` to use the Desktop client.
Desktop keeps the remote machine (m4) and sign-in details in `~/.hermes`
and `~/.config/Hermes`. On a fresh install use **Remote machine** → **Sign in**.

Both packages use the same Git revision in `flake.lock`. To update them
to the latest commit on the upstream default branch, run on Mini:

```sh
cd ~/nix-config
nix flake update hermes-agent
nix build --no-link .#hermes-agent .#hermes-desktop
sudo nixos-rebuild switch --flake .#Mini
```

Quit and reopen Hermes to use the new build.
The standalone Home Manager commands below are for non-NixOS installations.

## Day-to-day

```sh
# Edit modules/common.nix or hosts/mini.nix, then:
home-manager switch --flake ~/nix-config#ultsaza@Mini

# Rollback to previous generation:
home-manager generations
/nix/store/<id>-home-manager-generation/activate

# Update all inputs:
nix flake update
home-manager switch --flake ~/nix-config#ultsaza@Mini
```

## Boundary: nix-config vs chezmoi (`~/dotfiles`)

This flake and chezmoi are **complementary**, not overlapping. Rule of thumb:

| Concern                          | Owned by    | Why                                                       |
| -------------------------------- | ----------- | --------------------------------------------------------- |
| CLI tool inventory (what's installed) | nix-config  | Declarative, reproducible across hosts, easy rollback     |
| `programs.direnv` / `fzf` / `bat` / `zoxide` config | nix-config  | Native HM modules; no per-host templating needed          |
| Hyprland config (`~/.config/hypr/`)     | chezmoi     | Complex per-host templating already in place              |
| aerospace (macOS)                | chezmoi     | macOS-only, templated                                     |
| Neovim config (`~/.config/nvim/`)       | chezmoi     | Existing investment, lua-heavy                            |
| Zed settings/keymap/tasks (Linux) | chezmoi | `private_dot_config/private_zed/`; NixOS provides `zed-editor`, `nixd` and `nixfmt` |
| VSCode settings/keybindings      | chezmoi     | Already managed under `private_dot_config/Code/`          |
| lazygit, wireplumber, Code, hypr `.config/` subdirs | chezmoi | Listed in `chezmoi managed` output            |
| Claude Code / Codex configs      | chezmoi     | Templated under `dot_claude/` `dot_codex/`                |
| `~/.zshrc`, `~/.p10k.zsh`, `~/.gitconfig` | **loose** (neither) | oh-my-zsh + p10k installer wrote these; leave alone for now |

**Do not enable** `programs.lazygit`, `programs.neovim`, `programs.zsh`, or any
HM module whose target file is chezmoi-managed — that creates a write conflict
on `home-manager switch`.

## Known overlap with apt

These packages are installed via both apt and nix:
`gh`, `helix` (binary `hx`), `btop`, `fastfetch`, `jq`, `lazygit` (if present).

The Nix versions win in PATH because `~/.nix-profile/bin` precedes
`/usr/bin` in the standard profile. The apt versions sit unused but harmless.
Purge them at leisure with `sudo apt remove <pkg>` if you want a clean state.

## Source

- Repo: `~/nix-config`
- Determinate Nix already provides `flakes` + `nix-command` experimentally enabled.
- After first switch, the `home-manager` CLI is in PATH from
  `~/.nix-profile/bin/home-manager`.
