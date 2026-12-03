Pi-hole v6 for QNAP ARMv7 32KB pagesize. Statically compiled FTL v6.9 + Debian Bookworm runtime. Ready for TS-431P3 and similar.

# Pi-hole v6.9 for QNAP NAS (ARMv7 - 32KB Page Size)

Custom-built **Pi-hole FTL v6.9** image specifically designed for **QNAP NAS devices** with ARMv7 CPUs and 32KB memory page size (e.g., TS-431P3 with Annapurna Labs AL314 kernel).

## Why This Image?

Official Pi-hole Docker images crash on QNAP NAS models with 32KB kernel page size due to binary incompatibility (Segmentation Fault). This image solves that by:

- **Statically compiled FTL** with `-static -Wl,-z,max-page-size=32768` linker flag
- **Alpine 3.20 builder** (mbedtls 4.0.0 compiled from source) + **Debian 12 Bookworm Slim runtime**
- Includes **web interface** and **CLI tools** (`pihole`, `pihole-FTL`). Pi-hole v6 serves the web UI from FTL itself, so lighttpd and PHP are no longer needed.
- Full **ARMv7** (32-bit) compatibility
- Official Pi-hole web assets and scripts from upstream (`pihole/pihole:2026.11.0`)

## Supported Hardware

✅ **Tested & Verified:** QNAP TS-431P3 (Alpine AL314 CPU)  
⚠️ **Likely Compatible:** TS-431P2, TS-231P3, and other ARMv7 QNAP NAS models with 32KB page kernels

## Tags

| Tag | FTL | Docker Pi-hole assets | Runtime |
|---|---|---|---|
| `v6.9`, `latest` | v6.9 | 2026.11.0 | Debian 12 Bookworm Slim |
| `v6.6.2-debian` | v6.6.2 | - | Debian 11 Bullseye Slim |

## Quick Start

### Using Docker Compose (Recommended for Container Station)

```yaml
networks:
  qnet_static:
    driver: qnet
    driver_opts:
      iface: "eth0"
    ipam:
      driver: qnet
      options:
        iface: "eth0"
      config:
        - subnet: 192.168.1.0/24
          gateway: 192.168.1.1

services:
  pihole:
    image: javiocu/pihole-qnap-32k:v6.9
    container_name: pihole
    hostname: pihole
    restart: unless-stopped
    networks:
      qnet_static:
        ipv4_address: 192.168.1.94
    mac_address: 02:42:C0:A8:01:5E
    cap_add:
      - NET_ADMIN
    volumes:
      - /share/Container/pihole/etc:/etc/pihole
      - /share/Container/pihole/dnsmasq:/etc/dnsmasq.d
    environment:
      - TZ=Europe/Madrid
```

### First Run

Access the web interface at: `http://192.168.1.94/admin`

```bash
# Get the random password from logs
docker logs pihole | grep -i password
# Or set a new one
docker exec -it pihole pihole setpassword
```

## Integration with WireGuard

```yaml
services:
  pihole:
    image: javiocu/pihole-qnap-32k:v6.9
    container_name: pihole
    networks:
      qnet_static:
        ipv4_address: 192.168.1.94
    # ...

  wireguard:
    image: your-wireguard-image:latest
    container_name: wireguard
    depends_on:
      - pihole
    network_mode: service:pihole
    # ...
```

## Upgrading from v6.6.2-debian or v6.4

```bash
cd /share/Container/pihole
docker-compose down
cp -r etc etc-backup-$(date +%Y%m%d)
# Edit docker-compose.yml → change image to v6.9
docker-compose up -d
```

All settings, blocklists, and custom DNS entries are preserved. You can also create a backup from the web UI (Settings → Teleporter) before upgrading.

## Building from Source

The Dockerfile expects the FTL source code and the mbedtls 4.0.0 tarball next to it. Download both on the host first, so the build does not depend on GitHub connectivity from inside the container:

```bash
git clone --depth 1 --branch v6.9 [https://github.com/pi-hole/FTL.git](https://github.com/pi-hole/FTL.git) FTL
curl -L -o mbedtls-4.0.0.tar.bz2 \
  [https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-4.0.0/mbedtls-4.0.0.tar.bz2](https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-4.0.0/mbedtls-4.0.0.tar.bz2)
```

Build for ARMv7 (emulated on x86_64 with QEMU/buildx, about 15-20 minutes):

```bash
docker buildx build --platform linux/arm/v7 \
  -t javiocu/pihole-qnap-32k:v6.9 \
  --output type=docker \
  .
```

To load the image on the NAS without Docker Hub:

```bash
docker save -o pihole-qnap-32k-v6.9.tar javiocu/pihole-qnap-32k:v6.9
# copy the .tar to the NAS, then on the NAS:
docker load -i /share/Public/pihole-qnap-32k-v6.9.tar
```

## Known Limitations

- `pihole -v` may show `Core N/A`, `Web N/A` and `FTL vDev`. This is cosmetic: DNS filtering and the web interface work normally.
- The `ENTRYPOINT` runs `pihole-FTL no-daemon` directly, without the official Pi-hole startup script.

## Technical Details

| | |
|---|---|
| **FTL Version** | v6.9 |
| **Docker Pi-hole assets** | 2026.11.0 (Core v6.6) |
| **Builder** | Alpine 3.20 |
| **Runtime** | Debian 12 Bookworm Slim |
| **mbedtls** | 4.0.0 (compiled from source) |
| **Linking** | Static (`-static -Wl,-z,max-page-size=32768`) |
| **Web Server** | Built into FTL |
| **Architecture** | linux/arm/v7 |

## Changelog

### v6.9 (2026-12)
- Updated to Pi-hole FTL v6.9 (Docker Pi-hole 2026.11.0)
- Runtime moved from Debian Bullseye to Debian 12 Bookworm Slim (Bullseye security repositories are no longer available)
- Builder moved to Alpine 3.20, with mbedtls 4.0.0 compiled from source (FTL v6.9 does not build against mbedtls 3.x)
- Official web assets pinned to `pihole/pihole:2026.11.0` instead of `latest`
- Removed lighttpd and PHP from the runtime

### v6.6.2-debian (2026-05)
- Updated to Pi-hole FTL v6.6.2
- Debian Bookworm builder, nettle 3.10.2 and mbedtls 4.0.0 compiled from source
- Debian Bullseye runtime preserved

### v6.4 (2026-02)
- Updated to Pi-hole FTL v6.4
- Alpine-based static compilation

### v6.3-debian (2025-12)
- Initial release with 32KB page size support

## License & Credits

Unofficial build of [Pi-hole®](https://pi-hole.net) for QNAP compatibility.  
Pi-hole® is licensed under the **EUPL v1.2**.  
Not affiliated with or endorsed by Pi-hole LLC.

## Source & Support

- 🔧 Build issues: [GitHub](https://github.com/javiocu/pihole-qnap-32k/issues)
- 💬 General Pi-hole: [discourse.pi-hole.net](https://discourse.pi-hole.net/)