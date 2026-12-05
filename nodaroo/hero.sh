#!/usr/bin/env bash
# HERO Emulator V2 on Nodaroo Debian 13 (Docker VPS).
# Private VNC by default; optionally use an allocated extra port with TLS.
set -Eeuo pipefail
umask 077

ROOT=/opt/nroemu
JAR=$ROOT/emulators/HERO-Emulator-V2.jar
JAVA=/opt/java17/bin/java
BIN=/usr/local/bin/hero
URL=https://raw.githubusercontent.com/russel2138/tgll/main/nodaroo/hero.sh
DISPLAY=:1
XAUTHORITY=$ROOT/.Xauthority
export DISPLAY XAUTHORITY
PORT=5901
MODE=local
CONFIG=$ROOT/vnc-port.conf
if [[ -f "$CONFIG" ]]; then
  read -r MODE PORT < "$CONFIG"
fi
[[ "$MODE" == local || "$MODE" == public ]] || { echo "Invalid VNC mode" >&2; exit 1; }
[[ "$PORT" =~ ^[1-9][0-9]{0,4}$ ]] && (( PORT >= 1024 && PORT <= 65535 )) || { echo "Invalid VNC port" >&2; exit 1; }
PASS=$ROOT/vnc.passwd
PASS_TXT=$ROOT/vnc-password.txt

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
[[ $EUID == 0 ]] || die "Run as root inside your VPS."

install_runtime() {
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y \
    ca-certificates curl openssl procps iproute2 util-linux \
    tigervnc-standalone-server tigervnc-tools xauth xdotool x11-utils \
    libxext6 libxrender1 libxtst6 libxi6 libxrandr2 libxinerama1 \
    libfreetype6 fontconfig fonts-dejavu-core libasound2t64
  if [[ ! -x "$JAVA" ]]; then
    local stage
    stage=$(mktemp -d)
    (
      trap 'rm -rf "$stage"' EXIT
      curl --fail --location --retry 3 --proto '=https' \
        https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jre/hotspot/normal/eclipse \
        -o "$stage/jre.tar.gz"
      mkdir "$stage/java"
      tar -xzf "$stage/jre.tar.gz" -C "$stage/java" --strip-components=1
      "$stage/java/bin/java" -version
      mkdir -p /opt/java17
      cp -a "$stage/java/." /opt/java17/
    )
  fi
  "$JAVA" -version
  mkdir -p "$ROOT/emulators"
  if [[ ! -s "$JAR" && -s /root/HERO-Emulator-V2.jar ]]; then
    install -m 600 /root/HERO-Emulator-V2.jar "$JAR"
  fi
  if [[ "$(readlink -f "$0")" != "$BIN" ]]; then
    install -m 755 "$0" "$BIN"
  fi
  echo "Installed. Upload HERO-Emulator-V2.jar to $JAR (or /root/ then run hero install again)."
  ln -sf "$BIN" /usr/local/bin/console
  echo "Run: console"
}

# Check both PID and the expected executable/argument to avoid killing reused PIDs.
pid_for() {
  local kind=$1 pid pattern
  [[ -r "$ROOT/$kind.pid" ]] || return 1
  read -r pid < "$ROOT/$kind.pid"
  [[ "$pid" =~ ^[0-9]+$ && -r /proc/$pid/cmdline ]] || return 1
  case "$kind" in
    vnc) pattern='Xtigervnc :1 ' ;;
    hero) pattern="$JAVA -Xms64m -Xmx384m -jar $JAR" ;;
    *) return 1 ;;
  esac
  tr '\0' ' ' < "/proc/$pid/cmdline" | grep -Fq -- "$pattern" || return 1
  printf '%s\n' "$pid"
}

stop_one() {
  local kind=$1 pid i
  if pid=$(pid_for "$kind"); then
    kill "$pid" 2>/dev/null || true
    for i in $(seq 1 30); do
      pid_for "$kind" >/dev/null || break
      sleep 0.2
    done
    if pid_for "$kind" >/dev/null; then
      kill -KILL "$pid" 2>/dev/null || true
    fi
  fi
  rm -f "$ROOT/$kind.pid"
}

maximize() {
  local pid win i
  pid=$(pid_for hero) || return 1
  for i in $(seq 1 20); do
    win=$(xdotool search --onlyvisible --pid "$pid" 2>/dev/null | head -n 1 || true)
    if [[ -z "$win" ]]; then
      win=$(xdotool search --onlyvisible --name HERO 2>/dev/null | head -n 1 || true)
    fi
    if [[ -n "$win" ]]; then
      xdotool windowmove "$win" 0 0
      xdotool windowsize "$win" 1280 800
      return 0
    fi
    sleep 1
  done
  return 1
}

start() {
  local i ready=0 passwd_cmd localhost=yes security=VncAuth
  if [[ "$MODE" == public ]]; then
    localhost=no
    security=TLSVnc
  fi
  [[ -x "$JAVA" ]] || die "Run hero install first."
  if [[ ! -s "$JAR" && -s /root/HERO-Emulator-V2.jar ]]; then
    install -m 600 /root/HERO-Emulator-V2.jar "$JAR"
  fi
  [[ -s "$JAR" ]] || die "Upload your HERO JAR to $JAR first."
  if ! pid_for vnc >/dev/null; then
    stop_one hero
    if [[ ! -s "$PASS_TXT" ]]; then
      openssl rand -hex 4 > "$PASS_TXT"
    fi
    passwd_cmd=$(command -v tigervncpasswd || command -v vncpasswd)
    "$passwd_cmd" -f < "$PASS_TXT" > "$PASS"
    touch "$XAUTHORITY"
    xauth -f "$XAUTHORITY" add :1 . "$(mcookie)"
    # Direct X server: no desktop, systemd, clipboard dialog or tmux.
    nohup setsid /usr/bin/Xtigervnc :1 -geometry 1280x800 -depth 24 \
      -rfbport "$PORT" -localhost "$localhost" -SecurityTypes "$security" \
      -PasswordFile "$PASS" -auth "$XAUTHORITY" -nolisten tcp \
      </dev/null >> "$ROOT/vnc.log" 2>&1 9>&- &
    echo "$!" > "$ROOT/vnc.pid"
    for i in $(seq 1 30); do
      if xdpyinfo >/dev/null 2>&1 && pid_for vnc >/dev/null; then ready=1; break; fi
      sleep 0.3
    done
    if [[ "$ready" != 1 ]]; then
      tail -n 30 "$ROOT/vnc.log" >&2 || true
      stop_one vnc
      die "VNC did not start."
    fi
  fi
  if ! pid_for hero >/dev/null; then
    (
      cd "$ROOT"
      exec nohup setsid "$JAVA" -Xms64m -Xmx384m -jar "$JAR"
    ) </dev/null >> "$ROOT/hero.log" 2>&1 9>&- &
    echo "$!" > "$ROOT/hero.pid"
    sleep 2
  fi
  if ! pid_for hero >/dev/null; then
    tail -n 30 "$ROOT/hero.log" >&2 || true
    die "HERO failed to start."
  fi
  maximize || echo "Window not found yet; retry with hero maximize."
  status
  show_vnc
}

status() {
  printf 'VNC PID: %s\n' "$(pid_for vnc || echo stopped)"
  printf 'HERO PID: %s\n' "$(pid_for hero || echo stopped)"
}

update() {
  local tmp
  tmp=$(mktemp /usr/local/bin/.hero.XXXXXX)
  (
    trap 'rm -f "$tmp"' EXIT
    curl --fail --location --retry 3 --proto '=https' "$URL" -o "$tmp"
    bash -n "$tmp"
    chmod 755 "$tmp"
    mv -f "$tmp" "$BIN"
  )
  ln -sf "$BIN" /usr/local/bin/console
  echo "Launcher updated; existing processes and JAR unchanged."
}

show_vnc() {
  if [[ "$MODE" == public ]]; then
    echo "VNC: public extra port (TLSVnc); internal port $PORT."
    echo "Use the hostname and external port shown in Nodaroo."
  else
    echo "VNC: 127.0.0.1::$PORT through SSH tunnel."
  fi
  echo "Password: pass (inside console)"
}

configure_port() {
  local value=${1:-}
  case "$value" in
    local) printf 'local 5901\n' > "$CONFIG" ;;
    *)
      [[ "$value" =~ ^[1-9][0-9]{0,4}$ ]] && (( value >= 1024 && value <= 65535 )) || die "Usage: port local OR port INTERNAL_PORT (1024-65535)"
      printf 'public %s\n' "$value" > "$CONFIG"
      ;;
  esac
  echo "Saved VNC configuration. Run restart to apply (or start if stopped)."
}

console() {
  local line command arg extra rc
  echo "HERO console ready. Type help for commands."
  while true; do
    printf 'nro> '
    IFS= read -r line || break
    read -r command arg extra <<< "$line"
    case "$command" in
      '') continue ;;
      exit|quit) break ;;
      start|stop|restart|status|logs|pass|maximize|update|vnc|port|help)
        if [[ -n "$extra" || ( "$command" != port && -n "$arg" ) ]]; then
          echo "Unexpected argument. Type help."
          continue
        fi
        if [[ -n "$arg" ]]; then
          "$BIN" "$command" "$arg" || echo "Command failed."
        elif "$BIN" "$command"; then
          if [[ "$command" == update ]]; then exec "$BIN" console; fi
        else
          echo "Command failed."
        fi
        ;;
      *) echo "Unknown command. Type help." ;;
    esac
  done
}

cmd=${1:-console}
mkdir -p "$ROOT/emulators"
if ! command -v flock >/dev/null; then
  [[ "$cmd" == install ]] || die "Run hero install first."
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y util-linux
fi
if [[ "$cmd" == console ]]; then
  console
  exit 0
fi
exec 9>"$ROOT/.hero.lock"
flock 9
case "$cmd" in
  install) install_runtime ;;
  start) start ;;
  stop) stop_one hero; stop_one vnc ;;
  restart) stop_one hero; stop_one vnc; start ;;
  status) status ;;
  maximize) maximize ;;
  pass) cat "$PASS_TXT" ;;
  logs) tail -n 60 "$ROOT/hero.log" "$ROOT/vnc.log" 2>/dev/null || true ;;
  update) update ;;
  vnc) show_vnc ;;
  port) if [[ $# == 1 ]]; then show_vnc; else configure_port "$2"; fi ;;
  help) echo "start stop restart status logs pass maximize update vnc port [local|INTERNAL_PORT] exit" ;;
  *) die "Unknown command: $cmd" ;;
esac
