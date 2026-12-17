# modules/openwebui.nix
{ config, pkgs, ... }: {

  services.open-webui = {
    enable = true;
    port = 8080;
    host = "0.0.0.0";
    # OPENAI_API_KEY comes from the sops-decrypted secret so Open WebUI can
    # authenticate to litellm through Caddy; no plaintext key in the store.
    environmentFile = "/run/secrets/llm.env";
    environment = {
      ENABLE_OLLAMA_API = "False";
      ENABLE_OPENAI_API = "True";
      OPENAI_API_BASE_URL = "http://127.0.0.1:8000/v1";
      ENABLE_WEB_SEARCH = "True";
      WEB_SEARCH_ENGINE = "duckduckgo";
    };
  };

  # Open WebUI binds 0.0.0.0; keep it reachable for LAN clients only.
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp -s ${config.llm.lanCidr} --dport 8080 -j nixos-fw-accept
  '';
}
