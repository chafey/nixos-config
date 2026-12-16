{ config, pkgs, ... }:

let
  yamlFormat = pkgs.formats.yaml { };
  litellmConfig = yamlFormat.generate "litellm-config.yaml" {
    model_list = [
      {
        model_name = "ds41";
        litellm_params = {
          model = "openai/ds41";
          api_base = "http://nixostr:4000/v1";
          #api_key = "sk-local-dummy";
        };
      }
      {
        model_name = "q38fn";
        litellm_params = {
          model = "openai/q38fn";
          api_base = "http://nixosai:4001/v1";
          #api_key = "os.environ/VLLM_API_KEY";
        };
      }
    ];
    general_settings = {
      master_key = "sk-local-proxy-key";
    };
  };
in
{
  systemd.services.litellm = {
    description = "LiteLLM OpenAI-Compatible Routing Proxy";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      DynamicUser = true;
      ExecStart = "${pkgs.litellm}/bin/litellm --config ${litellmConfig} --host 127.0.0.1 --port 5000";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
  services.caddy = {
    enable = true;
    virtualHosts.":8000".extraConfig = ''
      reverse_proxy http://localhost:5000 {
        header_up +Authorization "Bearer sk-local-proxy-key"
      }
    '';
  };
}
