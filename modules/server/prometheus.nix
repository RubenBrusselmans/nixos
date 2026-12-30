{
  pkgs,
  ...
}:

{
  services.prometheus.exporters.node = {
    enable = true;
    port = 9100;
    enabledCollectors = [ "textfile" ];
    extraFlags = [ "--collector.textfile.directory=/run/gpu-metrics" ];
  };

  # amdgpu sysfs -> textfile collector: basic GPU metrics for grafana,
  # replacing the in-cluster device-metrics-exporter. The timer keeps
  # /run/gpu-metrics/gpu.prom fresh; the node exporter scrapes it on
  # every scrape of :9100.
  systemd.services.gpu-metrics-textfile = {
    description = "AMD GPU sysfs metrics for the node exporter textfile collector";
    path = [
      pkgs.coreutils
      pkgs.gawk
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      set -u
      dir=/run/gpu-metrics
      out=$dir/gpu.prom
      tmp=$dir/gpu.prom.tmp
      mkdir -p "$dir"
      {
        echo '# HELP gpu_temp_celsius GPU edge temperature in celsius.'
        echo '# TYPE gpu_temp_celsius gauge'
        echo '# HELP gpu_temp_junction_celsius GPU junction (hotspot) temperature in celsius.'
        echo '# TYPE gpu_temp_junction_celsius gauge'
        echo '# HELP gpu_temp_mem_celsius GPU VRAM temperature in celsius.'
        echo '# TYPE gpu_temp_mem_celsius gauge'
        echo '# HELP gpu_utilization_percent GPU utilization in percent.'
        echo '# TYPE gpu_utilization_percent gauge'
        echo '# HELP gpu_vram_used_bytes GPU VRAM used in bytes.'
        echo '# TYPE gpu_vram_used_bytes gauge'
        echo '# HELP gpu_vram_total_bytes GPU VRAM total in bytes.'
        echo '# TYPE gpu_vram_total_bytes gauge'
        echo '# HELP gpu_power_watts GPU average package power in watts.'
        echo '# TYPE gpu_power_watts gauge'
        echo '# HELP gpu_fan_rpm GPU fan speed in rpm.'
        echo '# TYPE gpu_fan_rpm gauge'
        for cardpath in /sys/class/drm/card[0-9]*; do
          [ -f "$cardpath/device/gpu_busy_percent" ] || continue
          card=$(basename "$cardpath")
          dev=$cardpath/device
          hwmon=
          for h in $dev/hwmon/hwmon[0-9]*; do
            if [ -d "$h" ]; then
              hwmon=$h
              break
            fi
          done
          [ -n "$hwmon" ] || continue
          for tlabel in "$hwmon"/temp[0-9]*_label; do
            [ -f "$tlabel" ] || continue
            label=$(cat "$tlabel")
            case "$label" in
              edge) metric=gpu_temp_celsius ;;
              junction) metric=gpu_temp_junction_celsius ;;
              mem) metric=gpu_temp_mem_celsius ;;
              *) continue ;;
            esac
            input=$(cat "$hwmon"/$(basename "$tlabel" _label)_input 2>/dev/null) || true
            [ -n "$input" ] || continue
            val=$(awk -v v="$input" 'BEGIN { printf "%.1f", v/1000 }')
            printf '%s{gpu="%s"} %s\n' "$metric" "$card" "$val"
          done
          util=$(cat "$dev/gpu_busy_percent" 2>/dev/null) || true
          [ -n "$util" ] && printf 'gpu_utilization_percent{gpu="%s"} %s\n' "$card" "$util"
          used=$(cat "$dev/mem_info_vram_used" 2>/dev/null) || true
          [ -n "$used" ] && printf 'gpu_vram_used_bytes{gpu="%s"} %s\n' "$card" "$used"
          total=$(cat "$dev/mem_info_vram_total" 2>/dev/null) || true
          [ -n "$total" ] && printf 'gpu_vram_total_bytes{gpu="%s"} %s\n' "$card" "$total"
          power=$(cat "$hwmon/power1_average" 2>/dev/null) || true
          if [ -n "$power" ]; then
            val=$(awk -v v="$power" 'BEGIN { printf "%.2f", v/1000000 }')
            printf 'gpu_power_watts{gpu="%s"} %s\n' "$card" "$val"
          fi
          fan=$(cat "$hwmon/fan1_input" 2>/dev/null) || true
          [ -n "$fan" ] && printf 'gpu_fan_rpm{gpu="%s"} %s\n' "$card" "$fan"
        done
      } > "$tmp"
      mv "$tmp" "$out"
    '';
  };

  systemd.timers.gpu-metrics-textfile = {
    description = "Periodically write AMD GPU sysfs metrics for the textfile collector";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "30s";
      OnUnitActiveSec = "30s";
      AccuracySec = "1s";
    };
  };

  networking.firewall.allowedTCPPorts = [ 9100 ];
}
