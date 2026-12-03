# SCION lab plan

## Goal

Four SCION ASes in one ISD, connected in a chain. The lab shows both link
types used inside an ISD (CORE and PARENT/CHILD), beaconing, and path lookup
across several hops.

Based on the [SCION overview](https://docs.scion.org/en/latest/overview.html)
and the freestanding-network tutorial in the SCION docs.

## ASes and roles

| Node    | AS         | Role                |
|---------|------------|---------------------|
| scion-1 | 1-ff00:0:1 | core, voting and CA |
| scion-2 | 1-ff00:0:2 | core, voting and CA |
| scion-3 | 1-ff00:0:3 | non-core            |
| scion-4 | 1-ff00:0:4 | non-core            |

## Links

| Link                        | Type (seen from the left side)      | Underlay                                |
|-----------------------------|-------------------------------------|-----------------------------------------|
| scion-1:eth1 – scion-2:eth1 | CORE                                | 10.0.12.1/24 – 10.0.12.2/24, UDP 50000 |
| scion-2:eth2 – scion-3:eth1 | CHILD (scion-3's parent is scion-2) | 10.0.23.2/24 – 10.0.23.3/24, UDP 50000 |
| scion-3:eth2 – scion-4:eth1 | CHILD (scion-4's parent is scion-3) | 10.0.34.3/24 – 10.0.34.4/24, UDP 50000 |

Expected path from scion-4 to scion-1: an up segment 4 → 3 → 2, then a core
segment 2 → 1.

## Nodes (one per AS)

Each AS is one containerlab node, `scion-1` to `scion-4`, running the combined
image `scion:0.15.2` (`docker/scion/Dockerfile.scion`). The services reach each
other on 127.0.0.1, the same layout as the official tutorial.

The image's start script, `docker/scion/scion-entrypoint.sh`, runs all
services for the AS:

- `scion-control` and `scion-daemon` in the background
- `scion-router` in the foreground, so the container stops when the router
  stops

Run the `scion` tools in the same container.

The dispatcher also runs. SCION 0.15 doesn't need it for the router, control
service or daemon, but it answers SCMP echo requests for end hosts, so
`scion ping` needs it.

Router IPs are added with clab `exec` (`ip addr add ...`). The router connects
to the far end of each link when it starts, which needs those IPs and their
routes. The start script therefore waits until the underlay IPs listed in
`topology.json` are configured before it starts the router.

## Files per AS

The files are bind-mounted to `/etc/scion` in the AS's node.

```
config/asN/
  topology.json     isd_as, attributes (core for AS 1 and 2), mtu,
                    control_service cs 127.0.0.1:31000,
                    border_routers.br: internal_addr 127.0.0.1:31002,
                    one interface per link (isd_as, link_to, mtu,
                    underlay local/remote)
  br.toml           [general] id = "br", config_dir = "/etc/scion"
  cs.toml           [general] id = "cs"; beacon/path/trust DBs under /tmp
  sd.toml           [general] id = "sd"; path/trust DBs under /tmp;
                    [sd] address = "127.0.0.1:30255"
  dispatcher.toml   [dispatcher] id = "dispatcher", CS/DS service addresses
  keys/master0.key, master1.key        generated, gitignored
  certs/ISD1-B1-S1.trc                 generated, gitignored
  crypto/as/cp-as.pem, cp-as.key       generated, gitignored
```

The `.toml` files start from the samples that the binaries print themselves,
trimmed to the settings that differ from the defaults:

``` shell
sudo docker run --rm --entrypoint scion-router  scion:0.15.2 sample config
sudo docker run --rm --entrypoint scion-control scion:0.15.2 sample config
sudo docker run --rm --entrypoint scion-daemon  scion:0.15.2 sample config
```

The v0.15.2 samples are stored in `samples/` (`router.toml`, `control.toml`,
`daemon.toml`, `control-policy.yml`).

`scion-control sample policy` prints a sample beaconing policy. It is not
needed for this lab, because the defaults are fine.

## PKI

`gen-crypto.sh` runs `scion-pki testcrypto` inside one of the images
(`docker run --rm --entrypoint scion-pki`). It is a hidden command in
`scion-pki` that creates all test crypto from one topology description file:

``` shell
scion-pki testcrypto -t scion-lab.topo -o gen
```

`scion-lab.topo` lists the ASes:

```yaml
ASes:
  "1-ff00:0:1": {core: true, voting: true, authoritative: true, issuing: true}
  "1-ff00:0:2": {core: true, voting: true, authoritative: true, issuing: true}
  "1-ff00:0:3": {cert_issuer: "1-ff00:0:2"}
  "1-ff00:0:4": {cert_issuer: "1-ff00:0:2"}
```

The script then copies the TRC (`gen/trcs/`) into `config/asN/certs/` and
`gen/ASff00_0_N/crypto/` into `config/asN/crypto/`. `testcrypto` doesn't create
master keys, so the script writes `keys/master0.key` and `keys/master1.key`
itself.

AS certificates are valid for 3 days by default (`--as-validity`). The script
uses 365 days, so the lab doesn't expire.

## Verification

- `docker exec clab-scion-lab-scion-4 scion address` returns `1-ff00:0:4,...`
- `scion showpaths 1-ff00:0:1` in scion-4 lists the path 4 → 3 → 2 → 1
- `scion ping 1-ff00:0:1,127.0.0.1 -c 3` in scion-4 succeeds
- The node logs (`docker logs clab-scion-lab-scion-1`) show the control service
  originating and registering beacons. All three services log to the same
  container log.

## Status

Done and verified: all 4 nodes run, `showpaths` finds 4 → 3 → 2 → 1, and
`scion ping` works between every AS in both directions.
