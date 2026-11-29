# Kubernetes deployment strategies

All manifests deploy into the `aceest` namespace (Pod Security level `restricted`). Every pod runs the image
`ghcr.io/2025tm93050/aceest-fitness:<version>` as a non-root user with a read-only root filesystem, health
probes on `/health`, CPU / memory / ephemeral-storage requests and limits, and a 5 s `preStop` sleep so it
keeps answering until it has left the Service endpoints (no failed requests when pods are replaced).

| Folder | Strategy | Releases | Rollback |
|---|---|---|---|
| `rolling-update/` | 4 pods replaced one at a time (`maxSurge: 1`, `maxUnavailable: 0`). Jenkins updates the image on every green build. | whatever Jenkins built last | `scripts/rollback.sh` (`kubectl rollout undo`), automatic if the rollout or smoke test fails |
| `blue-green/` | Blue (1.1.0) and green (1.2.0) run side by side; Service `aceest-bluegreen` points at one colour, `aceest-bluegreen-preview` at the other. | 1.1.0 / 1.2.0 | `scripts/blue-green.sh rollback`, an instant selector switch back |
| `canary/` | 4 stable + 1 canary pod behind Service `aceest-canary-traffic`, so about 20 % of requests reach the canary. | 1.1.0 / 1.2.0 | `scripts/canary.sh rollback` (canary scaled to 0) |
| `ab-testing/` | The gateway splits users 50/50 (sticky cookie, `X-Variant: A\|B` header to force one). | 1.1.0 / 1.2.0 | `scripts/ab-test.sh rollback`: variant B's Service selects the A pods, so every user gets A (`restore` undoes it) |
| `shadow/` | Live answers users; the gateway mirrors every request to the shadow release and drops its answers. | 1.1.0 / 1.2.0 | scale `aceest-shadow` to 0: mirroring stops, users are not affected because they never see the shadow |
| `gateway/` | nginx on NodePort `30080` with one path per strategy and a status page at `/`. | nginx 1.30 | - |

## Scripts

```bash
k8s/scripts/deploy-all.sh                         # deploy everything and wait until ready
k8s/scripts/traffic.sh canary 100                 # count which release answered 100 requests
k8s/scripts/rolling-update.sh <image> [reason]    # rolling update with automatic rollback
k8s/scripts/rollback.sh [revision]                # manual rollback of the rolling update
k8s/scripts/smoke-test.sh <url> <version>         # used by Jenkins after each deployment
k8s/scripts/blue-green.sh status|switch|rollback
k8s/scripts/canary.sh status|start|increase|promote|rollback
k8s/scripts/ab-test.sh [users]                    # split, stickiness and forced variants
k8s/scripts/ab-test.sh rollback|restore           # end the experiment (everyone on A) / bring B back
k8s/scripts/shadow-check.sh [requests]            # live answers, shadow receives mirrored copies
k8s/scripts/load-check.sh <path> [seconds]        # error count while something changes
```

The scripts use `GATEWAY_URL` (default `http://localhost:30080`) and need `kubectl`, `curl` and `jq`.
Minikube is started with `--ports=30080:30080`, so the gateway is reachable on the host at port 30080.
