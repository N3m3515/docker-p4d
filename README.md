# docker-p4d

Docker image for **linux-p4d** – the daemon that reads data from the Fröling S3200 heating controller
via a USB-serial adapter and stores it in a MySQL/MariaDB database (web interface on port 1111, MQTT).

- p4d written by *Jörg Wendel (linux at jwendel dot de)* – upstream: https://github.com/horchi/linux-p4d
- Docker image: `ghcr.io/n3m3515/docker-p4d` ([packages](https://github.com/N3m3515/docker-p4d/pkgs/container/docker-p4d))
- Platforms: `linux/amd64`, `linux/arm64`, `linux/arm/v7` (Raspberry Pi 64-bit and 32-bit)

The image is built from the upstream sources by GitHub Actions. The p4d version is set by
`ARG P4D_VERSION` in the [Dockerfile](Dockerfile) and is also used as image tag
(e.g. `ghcr.io/n3m3515/docker-p4d:0.11.10`).

> **Moved from Docker Hub:** the old image `n3m3515/docker-p4d` on Docker Hub (p4d 0.9.42) is no longer
> updated. Change your compose file to `ghcr.io/n3m3515/docker-p4d:latest`.

## License
This code is distributed under the terms and conditions of the GNU GENERAL PUBLIC LICENSE. See the file LICENSE for details.

## Disclaimer
USE AT YOUR OWN RISK. No warranty.
This software is a private contribution and not related to Fröling. It may not work with future updates of the S3200 firmware and can also cause unintended behavior. Use at your own risk!
THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

Die Software wurde für den Eigengebrauch erstellt. Sie wird kostenlos unter der GPLv2 veröffentlicht.

Es ist kein fertiges Produkt, die Software entstand als Studie was hinsichtlich der Kommunikation
mit der s3200 Steuerung möglich ist und kann Bastlern als Basis und Anregung für eigene Projekte dienen.

Es besteht kein Anspruch auf Funktion, jeder der sie einsetzen möchte
muss das Risiko selbst abschätzen können und wissen was er tut, insbesondere auch in
Hinblick auf die Einstellungen der Heizungsparameter und den damit verbundenen Risiken
hinsichtlich Fehlfunktion, Störung, Brand, etc. Falsche Einstellung können unter anderem
durch Bedienfehler und Fehler in dieser Software ausgelöst werden!
Die Vorgaben, Vorschriften und AGB des Herstellers der Heizung bleiben maßgebend!
Ich kann nicht ausschließen das es zu Fehlfunktionen oder unerwartetem Verhalten,
auch hinsichtlich der zur Heizung übertragenen Daten und damit verbundenen, mehr oder
weniger kritischen Fehlfunktionen derselben kommen kann!

## Donation
If p4d helps you, you can buy its author a cup of coffee :)

[![paypal](https://www.paypalobjects.com/de_DE/DE/i/btn/btn_donate_SM.gif)](https://www.paypal.com/cgi-bin/webscr?cmd=_s-xclick&hosted_button_id=KUF9ZAQ5UTHUN)

## Prerequisites
- USB-serial converter based on an FTDI chip, connected to COM1 on the Fröling mainboard
- A Linux host with Docker and the Docker Compose plugin

## Usage

### Install Docker (e.g. on a Raspberry Pi)

```sh
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER
```

Docker Compose is included as plugin (`docker compose …`).

### Full stack with MariaDB

```sh
curl -fsSL https://raw.githubusercontent.com/N3m3515/docker-p4d/main/docker-compose.yml -o docker-compose.yml
# edit passwords, SMTP settings and the serial device
docker compose up -d
docker compose logs -f p4d
```

See [docker-compose.yml](docker-compose.yml). The web interface is available at `http://<host>:1111`.

### External MySQL/MariaDB server

Use only the `p4d` service from the compose file, remove `depends_on` and point `DB_HOST` to your
database server. The database and user must exist:

```sql
CREATE DATABASE p4 CHARACTER SET utf8mb4;
CREATE USER 'p4'@'%' IDENTIFIED BY 'p4';
GRANT ALL PRIVILEGES ON p4.* TO 'p4'@'%';
```

## Configuration

### Environment variables

| ENV                | Default                 | Description                                                         |
|--------------------|-------------------------|---------------------------------------------------------------------|
| `TZ`               | `UTC`                   | Time zone, e.g. `Europe/Berlin`                                     |
| `DB_HOST`          | `localhost`             | MySQL/MariaDB host                                                  |
| `DB_PORT`          | `3306`                  | MySQL/MariaDB port                                                  |
| `DB_NAME`          | `p4`                    | Database name                                                       |
| `DB_USER`          | `p4`                    | Database user                                                       |
| `DB_PASS`          | `p4`                    | Database password                                                   |
| `SMTP_SERVER`      | `smtp.server.com`       | SMTP server hostname or IP                                          |
| `SMTP_PORT`        | `25`                    | SMTP port                                                           |
| `SMTP_MAIL_FROM`   | `user@domain.com`       | Sender address                                                      |
| `SMTP_TLS`         | `off`                   | `on` / `off`                                                        |
| `SMTP_AUTH`        | `off`                   | `on` / `off`                                                        |
| `SMTP_USERNAME`    | `username`              | SMTP user                                                           |
| `SMTP_PASSWORD`    | `password`              | SMTP password                                                       |
| `ENABLE_MOS`       | `true`                  | Start the internal mosquitto broker (port 1883)                     |
| `ENABLE_W1`        | `false`                 | Start `w1mqtt` for 1-Wire sensors                                   |
| `W1MQTT`           | `tcp://127.0.0.1:1883`  | MQTT broker URL used by `w1mqtt`                                    |
| `P4D_LOGLEVEL`     | `1`                     | p4d log level (`-l`)                                                |

All other settings (MQTT URL, aggregation, mail receivers, Home Assistant, …) are stored in the
database and are changed in the web interface under *Setup*.

### MQTT

The internal mosquitto listens on port 1883 **without authentication**
(see [rootfs/etc/mosquitto/conf.d/docker-p4d.conf](rootfs/etc/mosquitto/conf.d/docker-p4d.conf)).
To use your own broker set `ENABLE_MOS=false` and change the MQTT URL in the web interface.
To secure the internal broker mount your own config over `/etc/mosquitto/conf.d/docker-p4d.conf`.

### 1-Wire sensors

`w1mqtt` reads `/sys/bus/w1/devices` of the host. Set `ENABLE_W1=true` and run the container with
`privileged: true` (or bind-mount `/sys/bus/w1` read-only).

### Volumes

| Path in container               | Purpose                         |
|---------------------------------|---------------------------------|
| `/etc/p4d/scripts.d/user/`      | your own sensor/switch scripts  |
| `/var/lib/p4d/img/user/`        | your own images for the web UI  |

### Logs

p4d logs to stdout: `docker compose logs -f p4d`.
More details (e.g. web interface logins) with `P4D_LOGLEVEL=17`.

### Web interface

- The web port (default 1111) can be changed in the web interface (*Setup → webPort*). Adjust the
  port mapping in your compose file accordingly.
- Set `TZ` (e.g. `Europe/Berlin`), otherwise the container runs in UTC.
- Since p4d 0.10 the web interface needs a login (default user `p4` / password `p4` on an empty
  database).
- The image raises the web interface keep-alive timeout from 4 s to 30 s (build arg
  `WEB_PING_TIMEOUT_MS`). Upstream reconnects after 4 s without a message, but p4d sends none while
  it polls the S3200, so the page kept reloading and login inputs were cleared.
- The setup menus *Wifi* and *System Services* are hidden: they control NetworkManager and systemd of
  the host, which is not possible (and not wanted) from inside the container.
- p4d always uses the time zone `CET` internally (`TZ` is overridden by p4d). The image therefore
  includes `tzdata-legacy`, which provides the `CET` zone on Debian trixie.

## Upgrading from the old image (p4d 0.9.x)

p4d updates the database schema automatically on start. Nevertheless:

1. **Back up the database first**, e.g.
   `docker exec p4d_db mariadb-dump -u p4_user -pp4_pass p4_db | gzip > p4d-backup-$(date +%F).sql.gz`
2. Remove `AG_HISTORY` / `AG_INTERVAL` from your compose file – p4d ≥ 0.10 no longer accepts them in
   `daemon.conf`. Set *aggregateHistory* / *aggregateInterval* in the web interface instead.
3. `privileged: true` is no longer needed for the serial adapter (only for 1-Wire/GPIO).
4. Change the image to `ghcr.io/n3m3515/docker-p4d:latest`.
5. `docker compose pull && docker compose up -d`, then check `docker compose logs -f p4d`.
6. Reload the web interface without cache (Ctrl+F5) and log in.

Rollback: switch back to the old image tag and restore the backup.

## Building locally

```sh
docker build -t docker-p4d .
# another p4d release:
docker build --build-arg P4D_VERSION=0.11.10 -t docker-p4d:0.11.10 .
# multi-arch:
docker buildx build --platform linux/amd64,linux/arm64,linux/arm/v7 -t docker-p4d .
```

## Releasing (maintainer)

1. Set `ARG P4D_VERSION` in the Dockerfile to the new upstream tag
   ([tags](https://github.com/horchi/linux-p4d/tags)), open a pull request – the workflow builds all
   platforms without pushing.
2. Merge to `main` – the workflow pushes `latest` and `<P4D_VERSION>` to `ghcr.io/n3m3515/docker-p4d`.

No secrets needed, the workflow uses the built-in `GITHUB_TOKEN`. After the very first push set the
package visibility to *Public* (GitHub → Packages → docker-p4d → Package settings).
