# modules/litellm.nix
{ config, pkgs, ... }:

{
  # Use the native NixOS service for sandboxing, state directories, and
  # EnvironmentFile support. The bearer key comes from the sops-decrypted
  # /run/secrets/llm.env (LITELLM_MASTER_KEY), never from this repo or the store.
  services.litellm = {
    enable = true;
    host = "127.0.0.1";
    port = 4000;
    environmentFile = "/run/secrets/llm.env";

    # prisma calls Path.home() at import time. The native service runs as a
    # DynamicUser whose passwd home is "/" (not exported as $HOME), so Python
    # 3.13+ raises RuntimeError when resolving ~. Point HOME at the service's
    # writable StateDirectory instead.
    environment = {
      HOME = toString config.services.litellm.stateDir;
    };

    settings = {
      model_list = [
        {
          model_name = "ds41";
          litellm_params = {
            model = "openai/ds41";
            api_base = "http://nixostr:3000/v1";
            api_key = "none";
          };
        }
        {
          model_name = "q38fn";
          litellm_params = {
            model = "openai/q38fn";
            api_base = "http://nixosai:3001/v1";
            api_key = "none";
          };
        }
      ];
      general_settings = {
        store_model_in_db = false;
      };
    };
  };
}
