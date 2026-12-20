# Member 2: Docker and monitoring

Run these commands from the repository root with Docker Engine and Docker Compose installed.

```sh
read -rsp 'Grafana password: ' GRAFANA_ADMIN_PASSWORD; echo
export GRAFANA_ADMIN_PASSWORD
export APP_VERSION="$(git rev-parse --short HEAD)"
docker compose config -q
docker compose up -d --build --wait
docker compose ps
```

| Service | Local URL | What to check |
|---|---|---|
| Flask | http://127.0.0.1:5000 | Homepage, `/health`, `/version`, `/metrics` |
| Prometheus | http://127.0.0.1:9090/targets | The `releaseguard` target is UP |
| Grafana | http://127.0.0.1:3000 | Sign in as `admin` and open ReleaseGuard Overview |
| Alertmanager | http://127.0.0.1:9093 | Firing alerts show here |

Monitoring ports bind to localhost. Use an SSH tunnel for remote access. The Grafana password initializes a new volume and does not reset an existing password. `docker compose down` preserves the volumes.

## Test the monitoring stack

```sh
curl -fsS http://127.0.0.1:5000/health
curl -fsS http://127.0.0.1:5000/version
for i in $(seq 1 30); do curl -fsS http://127.0.0.1:5000/ >/dev/null; done
curl -fsS http://127.0.0.1:5000/metrics | grep flask_http_requests_total
docker compose exec -T prometheus promtool check config /etc/prometheus/prometheus.yml
docker compose exec -T alertmanager amtool check-config /etc/alertmanager/alertmanager.yml
```

Allow two or more scrapes before checking rates in Grafana. Run `(cd monitoring && promtool test rules alert-rules.test.yml)` if promtool is installed locally.

On a local demo stack only, run `docker compose stop app`. After about 90 seconds, check Prometheus and Alertmanager for `ReleaseGuardAppDown`. Start it again with `docker compose start app` and verify that UP returns and the alert clears. The example receiver shows alerts in Alertmanager only; to notify a real destination, set `ALERTMANAGER_CONFIG` to a private configuration outside Git. The HTTP error alert requires more than 5% 5xx responses and at least 20 requests in five minutes, sustained for two minutes.

## Integration notes

- The current Flask layout is `flask-app/app.py`. The image also supports `app/main.py` plus a root `requirements.txt` if the team moves it later. The image listens on port 5000 and takes the version from `APP_VERSION`.
- CI currently expects `app/main.py`, root `requirements.txt` and root `tests/`. Member 3 should align CI with the agreed layout before merging.
- For VM deployment, Member 4 can set `RELEASEGUARD_IMAGE` to the GHCR SHA tag and `APP_VERSION` to that SHA, then run `docker compose pull app` and `docker compose up -d --no-build --wait app`. Repeat with the last healthy SHA to restore the previous version. Keep registry credentials separate.
