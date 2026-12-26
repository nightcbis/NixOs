{ inputs, lib, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  hermes = inputs.hermes.packages.${system}.default;
  ollama = inputs.ollamaPkgs.legacyPackages.${system}.ollama-vulkan;
  host = "127.0.0.1:11434";
  contextLength = 65536;
  models = [ "qwen3.5:9b" "ministral-3:8b" ];

  webTools = pkgs.writeText "hermes-web-tools.json" (builtins.toJSON {
    web = {
      search_backend = "searxng";
      keyless_fallback = false;
      keyless_rescue = false;
    };
    mcp_servers.playwright = {
      command = "${pkgs.playwright-mcp}/bin/playwright-mcp";
      args = [ "--headless" "--isolated" ];
    };
  });

  # Merge only the managed settings, including on existing installations.
  python = pkgs.python3.withPackages (ps: [ ps.ruamel-yaml ]);
  configureWeb = pkgs.writeText "hermes-web-tools.py" ''
    import fcntl, json, os, sys, tempfile
    from pathlib import Path
    from ruamel.yaml import YAML

    path = Path.home() / ".hermes/config.yaml"
    yaml = YAML()
    yaml.preserve_quotes = True
    with path.with_suffix(".yaml.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if path.is_symlink():
            sys.exit("Refusing to overwrite a symlinked Hermes configuration")
        config = yaml.load(path) or {}
        settings = json.loads(Path(sys.argv[1]).read_text())
        if all(config.get(k, {}).get(key) == value
               for k, section in settings.items() for key, value in section.items()):
            sys.exit(0)
        for key, section in settings.items():
            config.setdefault(key, {}).update(section)
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
            target = Path(tmp.name)
        try:
            yaml.dump(config, target)
            if yaml.load(target) != config:
                sys.exit("Hermes YAML verification failed")
            os.replace(target, path)
        finally:
            target.unlink(missing_ok=True)
  '';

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
        --set SEARXNG_URL http://127.0.0.1:8888 \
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
  home.packages = [ ollama localHermes hermesWeb pkgs.playwright-mcp ];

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
    run ${python}/bin/python3 -I ${configureWeb} ${webTools}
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
