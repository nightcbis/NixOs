{ inputs, lib, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  hermes = inputs.hermes.packages.${system}.default;
  ollama = inputs.ollamaPkgs.legacyPackages.${system}.ollama-vulkan;
  host = "127.0.0.1:11434";
  contextLength = 65536;
  models = [ "qwen3.5:9b" "ministral-3:8b" ];

  defaults = (pkgs.formats.yaml { }).generate "hermes-local.yaml" {
    model = {
      default = builtins.head models;
      provider = "custom";
      base_url = "http://${host}/v1";
    };
    model_overrides.custom = lib.genAttrs models (_: { context_window = contextLength; });
    compression = {
      enabled = true;
      threshold = 0.75;
      threshold_tokens = builtins.div (contextLength * 3) 4;
    };
  };

  # Start Ollama only when Hermes is launched. The service waits for its API.
  localHermes = pkgs.symlinkJoin {
    name = "hermes-local";
    paths = [ hermes ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/hermes" \
        --run '${pkgs.systemd}/bin/systemctl --user start luna-ai.service || exit 1'
      ln -s hermes "$out/bin/hermes-local"
    '';
  };

  hermesWeb = pkgs.writeShellApplication {
    name = "hermes-web";
    runtimeInputs = [ pkgs.xdg-utils ];
    text = ''
      exec ${localHermes}/bin/hermes webapp --host 127.0.0.1 --port 9120 "$@"
    '';
  };
in {
  home.packages = [ ollama localHermes hermesWeb ];

  xdg.desktopEntries.hermes-web = {
    name = "Hermes Web";
    exec = "${hermesWeb}/bin/hermes-web";
    icon = "web-browser";
    categories = [ "Development" ];
  };

  # Seed a writable configuration once, keeping later edits and secrets local.
  home.activation.hermesConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e "$HOME/.hermes/config.yaml" && ! -L "$HOME/.hermes/config.yaml" ]]; then
      run mkdir -p -m 700 "$HOME/.hermes"
      run install -m 600 ${defaults} "$HOME/.hermes/config.yaml"
    fi
  '';

  systemd.user.services.luna-ai = {
    Unit.Description = "Local Ollama for Hermes on Luna";
    Service = {
      ExecStart = "${ollama}/bin/ollama serve";
      ExecStartPost = "${pkgs.curl}/bin/curl -fsS --noproxy '*' --retry 15 --retry-connrefused --retry-delay 1 -o /dev/null http://${host}/api/version";
      Environment = [
        "OLLAMA_HOST=${host}"
        "OLLAMA_VULKAN=1"
        "OLLAMA_NO_CLOUD=1"
        "OLLAMA_CONTEXT_LENGTH=${toString contextLength}"
        "OLLAMA_MAX_LOADED_MODELS=1"
        "OLLAMA_NUM_PARALLEL=1"
      ];
    };
  };

  xdg.desktopEntries.hermes-local = {
    name = "Hermes Local (Ollama)";
    exec = "${pkgs.kitty}/bin/kitty ${localHermes}/bin/hermes chat";
    icon = "utilities-terminal";
    categories = [ "Development" ];
  };
}
