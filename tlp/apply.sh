#!/usr/bin/env bash
# Run with: sudo bash <dotfiles>/tlp/apply.sh
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

src=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bak=/etc/tlp.d/backup-$(date +%Y%m%d-%H%M%S)
log=/tmp/tlp-apply-result.log

mkdir -p "$bak"
cp -a /etc/tlp.conf "$bak/tlp.conf"
for f in 01-x1c9.conf 01-x1c9-battery.conf 99-custom.conf; do
  [ -f /etc/tlp.d/$f ] && mv /etc/tlp.d/$f "$bak/$f.bak"
done

install -m 644 -o root -g root $src/tlp.conf /etc/tlp.conf
install -m 644 -o root -g root $src/01-x1c9.conf /etc/tlp.d/01-x1c9.conf

{
  echo "== backup: $bak"
  tlp start
  echo "== tlp-stat -c (non-default)"
  tlp-stat -c
  echo "== tlp-stat -p"
  tlp-stat -p
  echo "== per-core limits"
  for c in /sys/devices/system/cpu/cpu[0-9]*/cpufreq; do
    echo "$(basename "$(dirname "$c")") max=$(cat $c/scaling_max_freq) base=$(cat $c/base_frequency) cpuinfo_max=$(cat $c/cpuinfo_max_freq)"
  done
  echo "== tlp-stat -g"
  tlp-stat -g
  echo "== tlp-stat -b (thresholds)"
  tlp-stat -b | grep -iE 'thresh|charge_control' || true
  echo "== i915 PSR status"
  cat /sys/kernel/debug/dri/*/i915_edp_psr_status 2>&1 || true
  echo "== i915 FBC status"
  cat /sys/kernel/debug/dri/*/i915_fbc_status 2>&1 || true
  echo "== i915 DMC"
  cat /sys/kernel/debug/dri/*/i915_dmc_info 2>&1 || true
  echo "== i915 params"
  for p in enable_psr enable_fbc enable_dc enable_psr2_sel_fetch; do
    echo "$p=$(cat /sys/module/i915/parameters/$p 2>&1)"
  done
} 2>&1 | tee "$log"
chmod 644 "$log"
echo "Done. Log: $log"
