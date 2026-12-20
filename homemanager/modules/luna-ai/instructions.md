Help Andy maintain Luna from /home/andy/Git/NixOs. Work on hosts/luna/configuration.nix and homemanager/luna.nix as appropriate. Shared modules can affect Nika too. Preserve existing work. Check git status before editing. For changes, review git diff and test from the repository root with this command

    nix build --no-link --no-write-lock-file .#nixosConfigurations.Luna.config.system.build.toplevel

Report failures accurately. New files must be tracked for Git flakes to see them. Ask before staging or committing. Leave activation, reboot and privileged commands to Andy. Never read or print secrets.
