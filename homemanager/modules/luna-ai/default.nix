{ pkgs, ... }:

let
  model = "qwen3.5:9b";
  ollama = pkgs.ollama-vulkan;
  launcher = pkgs.writeShellApplication {
    name = "nix-ai";
    runtimeInputs = [ pkgs.systemd pkgs.curl pkgs.coreutils ollama pkgs.opencode ];
    text = ''
      cd "$HOME/Git/NixOs"
      export OLLAMA_HOST=127.0.0.1:11434
      systemctl --user start luna-ai.service
      curl -fs --retry 10 --retry-connrefused --retry-delay 1 \
        "http://$OLLAMA_HOST/api/version" >/dev/null
      # Keep model weights in Ollama's cache across rebuilds.
      if ! ollama show ${model} >/dev/null 2>&1; then
        ollama pull ${model}
      fi
      export OPENCODE_CONFIG="$HOME/.config/luna-ai/luna.json"
      export OPENCODE_DISABLE_MODELS_FETCH=true
      exec opencode "$@"
    '';
  };
in
{
  home.packages = [ ollama pkgs.opencode launcher ];
  home.file.".local/bin/nix-ai".source = "${launcher}/bin/nix-ai";
  xdg.configFile."luna-ai/luna.json".source = ./luna.json;
  xdg.configFile."luna-ai/instructions.md".source = ./instructions.md;

  # Started on demand by nix-ai, with no network listener outside Luna.
  systemd.user.services.luna-ai = {
    Unit.Description = "Local Ollama for Luna";
    Service = {
      ExecStart = "${ollama}/bin/ollama serve";
      Environment = [
        "OLLAMA_HOST=127.0.0.1:11434"
        "OLLAMA_VULKAN=1"
        "OLLAMA_NO_CLOUD=1"
        "OLLAMA_CONTEXT_LENGTH=32768"
      ];
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  xdg.desktopEntries.luna-ai = {
    name = "Luna NixOS AI";
    exec = "${pkgs.kitty}/bin/kitty ${launcher}/bin/nix-ai";
    icon = "utilities-terminal";
    categories = [ "Development" ];
  };
}
