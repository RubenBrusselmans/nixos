{ ... }:
{
  services.alloy = {
    enable = true;
    extraFlags = [ "--server.http.listen-addr=127.0.0.1:12345" ];
  };

  environment.etc."alloy/config.alloy".text = ''
    loki.write "loki" {
      endpoint {
        url = "http://loki.khazadum.net/loki/api/v1/push"
      }
    }

    local.file_match "containers" {
      path_targets = [
        {
          __path__ = "/var/log/containers/*.log",
          job      = "containers",
        },
      ]
    }

    discovery.relabel "containers" {
      targets = local.file_match.containers.targets

      rule {
        source_labels = ["__path__"]
        regex         = "/var/log/containers/(?P<pod>[^_]+)_(?P<namespace>[^_]+)_(?P<container>.+)-[0-9a-f]+\\.log"
        target_label  = "pod"
        replacement   = "$1"
      }

      rule {
        source_labels = ["__path__"]
        regex         = "/var/log/containers/(?P<pod>[^_]+)_(?P<namespace>[^_]+)_(?P<container>.+)-[0-9a-f]+\\.log"
        target_label  = "namespace"
        replacement   = "$2"
      }

      rule {
        source_labels = ["__path__"]
        regex         = "/var/log/containers/(?P<pod>[^_]+)_(?P<namespace>[^_]+)_(?P<container>.+)-[0-9a-f]+\\.log"
        target_label  = "container"
        replacement   = "$3"
      }
    }

    loki.source.file "containers" {
      targets    = discovery.relabel.containers.output
      forward_to = [loki.process.containers.receiver]
    }

    loki.process "containers" {
      stage.cri {}
      forward_to = [loki.write.loki.receiver]
    }

    loki.relabel "journal" {
      forward_to = []

      rule {
        source_labels = ["__journal__systemd_unit"]
        target_label  = "unit"
      }

      rule {
        source_labels = ["__journal_priority_keyword"]
        target_label  = "level"
      }
    }

    loki.source.journal "journal" {
      relabel_rules = loki.relabel.journal.rules
      forward_to    = [loki.write.loki.receiver]
      max_age       = "24h"
    }
  '';

  networking.hosts."192.168.10.2" = [ "loki.khazadum.net" ];

  systemd.services.alloy.serviceConfig.AmbientCapabilities = [ "CAP_DAC_READ_SEARCH" ];
}
