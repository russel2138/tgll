# Nodaroo Docker VPS (Debian 13)

HERO Emulator + TigerVNC server, accessible from macOS through the existing SSH port. No extra port, dedicated IP, desktop environment, tmux, or systemd is required.

## Install on Nodaroo (root SSH)

```bash
apt-get update && apt-get install -y ca-certificates curl
curl -fL https://raw.githubusercontent.com/russel2138/tgll/main/nodaroo/hero.sh -o /tmp/hero.sh
bash -n /tmp/hero.sh && bash /tmp/hero.sh install
```

Upload your trusted HERO-Emulator-V2.jar from your Mac (replace HOST and SSH_PORT):

```bash
scp -P SSH_PORT HERO-Emulator-V2.jar root@HOST:/opt/nroemu/emulators/
```

On the VPS, run `console`, then `start` and `pass` at the nro> prompt. Commands: `start`, `stop`, `restart`, `status`, `logs`, `pass`, `maximize`, `update`, `vnc`, `help`, `exit`. Existing installations can use `update` inside the console. Run `restart` once if migrating from the old extra-port configuration (this interrupts the game). The JAR and password are preserved.

## Connect from MacBook

Install TigerVNC Viewer from https://tigervnc.org/ if needed. In a separate Mac terminal (not inside the VPS):

```bash
ssh -fN -o ExitOnForwardFailure=yes -L 127.0.0.1:5901:127.0.0.1:5901 -p SSH_PORT root@HOST
```

Use the hostname and SSH port from Nodaroo, not port 5901 as the SSH port. Open TigerVNC Viewer, enter `127.0.0.1::5901`, and use the password from `pass`. VNC listens only on the VPS loopback and the SSH tunnel encrypts the connection. The provider must permit SSH local forwarding; if forwarding is refused, contact Nodaroo support. If local port 5901 is occupied, use local port 15901 in the forwarding command and Viewer while keeping the remote port 5901 unchanged.

Closing Viewer or the console should not stop the detached processes, but VPS restarts require `start` again. No automatic boot or uptime guarantee. Run only trusted JARs (launcher runs as container root). No Altare files changed.
