# Nodaroo Docker VPS (Debian 13)

Run the following as root over SSH:

```bash
apt-get update && apt-get install -y ca-certificates curl
curl -fL https://raw.githubusercontent.com/russel2138/tgll/main/nodaroo/hero.sh -o /tmp/hero.sh
bash -n /tmp/hero.sh && bash /tmp/hero.sh install
```

Upload your own trusted HERO-Emulator-V2.jar from your local machine (replace HOST and SSH_PORT):

```bash
scp -P SSH_PORT HERO-Emulator-V2.jar root@HOST:/opt/nroemu/emulators/
```

On the VPS: `hero start`, `hero status`, `hero pass`. VNC listens only on loopback. Open a second local terminal:

```bash
ssh -N -o ExitOnForwardFailure=yes -L 5901:127.0.0.1:5901 -p SSH_PORT root@HOST
````

Connect your VNC client to 127.0.0.1 port 5901 with the password from `hero pass`. SSH forwarding must be enabled by the provider; no public VNC port is required if it is. Keep the tunnel open while viewing. Closing the tunnel should not stop the detached app, but container restarts require `hero start` again. The installer does not configure automatic boot or guarantee the provider's persistence/uptime. Run only trusted JARs (the launcher currently runs as container root).

Other commands: `hero stop`, `hero restart`, `hero logs`, `hero maximize`, `hero update` (launcher only, does not change the JAR). No Altare files are changed.
