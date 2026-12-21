{ pkgs, ollama, hermes, ... }:

let
  host = "127.0.0.1:11434";
  manager = pkgs.writeShellApplication {
    name = "luna-models";
    runtimeInputs = [ pkgs.systemd pkgs.python3 ];
    text = ''exec python3 -I ${./models.py} "$@"'';
  };
  startOllama = ''
      export OLLAMA_HOST=${host}
      systemctl --user start luna-ai.service
      curl -fs --retry 10 --retry-connrefused --retry-delay 1 \
        "http://$OLLAMA_HOST/api/version" >/dev/null
  '';
  hermesLocal = pkgs.writeShellApplication {
    name = "hermes-local";
    runtimeInputs = [ pkgs.systemd pkgs.curl ollama hermes ];
    text = ''
      ${startOllama}
      if [[ "''${1:-}" == "--list" ]]; then
        exec ollama list
      fi
      exec hermes chat --provider custom --base-url "http://$OLLAMA_HOST/v1" \
        --model qwen3-coder:30b "$@"
    '';
  };
  launcher = pkgs.writeShellApplication {
    name = "nix-ai";
    runtimeInputs = [ pkgs.systemd pkgs.curl ollama pkgs.opencode ];
    text = ''
      cd "$HOME/Git/NixOs"
      ${startOllama}
      export OPENCODE_CONFIG="$HOME/.config/luna-ai/luna.json"
      export OPENCODE_DISABLE_MODELS_FETCH=true
      exec opencode "$@"
    '';
  };
in
{
  home.packages = [ ollama pkgs.opencode launcher hermesLocal ];
  home.file.".local/bin/nix-ai".source = "${launcher}/bin/nix-ai";
  xdg.configFile."luna-ai/luna.json".source = ./luna.json;
  xdg.configFile."luna-ai/instructions.md".source = ./instructions.md;

  home.file.".local/bin/luna-models".source = "${manager}/bin/luna-models";

  systemd.user.services.luna-ai = {
    Unit.Description = "Local Ollama for Luna";
    Service = {
      ExecStart = "${ollama}/bin/ollama serve";
      Environment = [
        "OLLAMA_HOST=${host}"
        "OLLAMA_VULKAN=1"
        "OLLAMA_NO_CLOUD=1"
        "OLLAMA_CONTEXT_LENGTH=32768"
        "OLLAMA_MAX_LOADED_MODELS=1"
        "OLLAMA_NUM_PARALLEL=1"
      ];
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  xdg.desktopEntries.hermes-local = {
    name = "Hermes Local (Ollama)";
    exec = "${pkgs.kitty}/bin/kitty ${hermesLocal}/bin/hermes-local";
    icon = "utilities-terminal";
    categories = [ "Development" ];
  };

  xdg.desktopEntries.luna-ai = {
    name = "Luna NixOS AI";
    exec = "${pkgs.kitty}/bin/kitty ${launcher}/bin/nix-ai";
    icon = "utilities-terminal";
    categories = [ "Development" ];
  };
}
