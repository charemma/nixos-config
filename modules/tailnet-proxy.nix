# tailnet-proxy.nix -- HTTPS names for local services, reachable over Tailscale only
#
# services = { radarr = 7878; } serves https://radarr.<domain>; the entry named
# by rootService is also served on <domain> itself. One wildcard certificate is
# issued through the Cloudflare DNS challenge, so nothing has to be public.
#
# Ports 80/443 are intentionally not opened in the firewall: tailscale0 is a
# trusted interface (tailscale.nix), every other interface stays closed.
#
# Needed outside this repo:
#   - DNS: A records <domain> and *.<domain> -> Tailscale IP of the host, DNS only
#   - tokenFile containing CF_DNS_API_TOKEN=... (permission Zone.DNS edit)
{ config, lib, ... }:

let
  cfg = config.services.tailnet-proxy;

  vhost = port: {
    useACMEHost = cfg.domain;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
    };
  };

  subdomains = lib.mapAttrs' (name: port: lib.nameValuePair "${name}.${cfg.domain}" (vhost port)) cfg.services;
in
{
  options.services.tailnet-proxy = {
    enable = lib.mkEnableOption "reverse proxy for local services on the tailnet";

    domain = lib.mkOption {
      type = lib.types.str;
      description = "Base domain of the service names.";
    };

    services = lib.mkOption {
      type = lib.types.attrsOf lib.types.port;
      description = "Subdomain to local port.";
    };

    rootService = lib.mkOption {
      type = lib.types.str;
      description = "Entry of services that also answers on the base domain.";
    };

    acmeEmail = lib.mkOption {
      type = lib.types.str;
      description = "Contact address for Let's Encrypt.";
    };

    tokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/secrets/cloudflare-dns.env";
      description = "Environment file with CF_DNS_API_TOKEN, kept out of the Nix store.";
    };
  };

  config = lib.mkIf cfg.enable {
    security.acme = {
      acceptTerms = true;
      defaults.email = cfg.acmeEmail;
      certs.${cfg.domain} = {
        extraDomainNames = [ "*.${cfg.domain}" ];
        dnsProvider = "cloudflare";
        environmentFile = cfg.tokenFile;
        group = config.services.nginx.group;
      };
    };

    services.nginx = {
      enable = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      # Media uploads and long streams must not be cut off.
      clientMaxBodySize = "0";
      virtualHosts = subdomains // {
        ${cfg.domain} = vhost cfg.services.${cfg.rootService};
      };
    };
  };
}
