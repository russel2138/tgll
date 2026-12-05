# Nodaroo Docker VPS (Debian 13)

Run as root over SSH:

```bash
apt-get update && apt-get install -y ca-certificates curl
curl -fL https://raw.githubusercontent.com/russel2138/tgll/main/nodaroo/hero.sh -o /tmp/hero.sh
bash -n /tmp/hero.sh && bash /tmp/hero.sh install
```

Upload your trusted HERO-Emulator-V2.jar from your local computer (replace HOST and SSH_PORT):

```bash
scp -P SSH_PORT HERO-Emulator-V2.jar root@HOST:/opt/nroemu/emulators/
```

Run `console` inside the VPS. At the nro> prompt enter commands without a prefix: `start`, `stop`, `restart`, `status`, `logs`, `pass`, `maximize`, `update`, `vnc`, `port`, `help`, `exit`. Updating the console does not replace the JAR or restart the running game. Existing installations can use `hero update` once to install the new console command.

## Direct VNC with allocated extra port

Check the Nodaroo dashboard for the extra TCP allocation (not the SSH port). In the console run `port INTERNAL_PORT` with the actual internal target port, then `restart` (or `start` if stopped). The setting persists in /opt/nroemu/vnc-port.conf. Use the dashboard public hostname and external port in a TLSVnc-compatible viewer, such as TigerVNC, with the password shown by `pass`. TLSVnc encrypts traffic but does not authenticate the server certificate; prefer SSH forwarding on untrusted networks. RealVNC compatibility is not guaranteed. Do not expose unencrypted VNC on the internet.

## SSH tunnel fallback (default)

Use `port local` and `restart` to return to loopback port 5901. Open a local terminal:

```bash
ssh -N -o ExitOnForwardFailure=yes -L 5901:127.0.0.1:5901 -p SSH_PORT root@HOST
```

Connect the viewer to localhost port 5901. SSH forwarding must be enabled by the provider. Closing the tunnel or console should not stop detached processes, but container restarts require starting the app again. No automatic boot or uptime guarantee. Run only trusted JARs (launcher runs as container root). No Altare files changed.
