# tailnet-proxy.nix -- HTTPS names for local services, reachable over Tailscale only
#
# services = { radarr = 7878; } serves https://radarr.<domain>; the entry named
# by rootService is also served on <domain> itself. One wildcard certificate is
# issued through the Cloudflare DNS challenge, so nothing has to be public.
#
# Ports 80/443 are intentionally not opened in the firewall: tailscale0 is a
# trusted interface (tailscale.nix), every other interface stays closed.
#
# Names are resolved by a small DNS server on this host, so nothing about the
# services shows up in public DNS.
#
# Needed outside this repo:
#   - Tailscale admin console, DNS: add this host as nameserver, restricted to <domain>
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

    address = lib.mkOption {
      type = lib.types.str;
      description = "Tailscale IPv4 address of this host, returned for <domain> and all names below it.";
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
        # The local DNS server answers for the domain too; check the challenge
        # against a public resolver instead.
        dnsResolver = "1.1.1.1:53";
      };
    };

    services.dnsmasq = {
      enable = true;
      # Only serves the tailnet; the host keeps its own resolver.
      resolveLocalQueries = false;
      settings = {
        interface = "tailscale0";
        bind-dynamic = true;
        no-resolv = true;
        no-hosts = true;
        address = "/${cfg.domain}/${cfg.address}";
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
