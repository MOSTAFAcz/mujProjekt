# Deployment na Kubernetes (Rancher / SPU Opava)

Aplikace běží v namespace **`mujprojekt`** na klastru `student-cluster`
(`rancher.kube.sspu-opava.cz`).

## Co je kde

| Součást | Manifest | Poznámka |
|---|---|---|
| PostgreSQL 18 + PVC na Ceph RBD | `postgres.yaml` | Deployment `postgres`, Service `db`, 5 Gi volume |
| FastAPI backend + vestavěný React frontend | `backend.yaml` | Deployment `backend`, Service `backend`, initContainer `migrate` spustí `alembic upgrade head` a `initial_data.py` |
| Ingress | `ingress.yaml` | `https://mujprojekt.kube.sspu-opava.cz` |
| Kustomizace | `kustomization.yaml` | cílový namespace + seznam zdrojů |

Image se nebuildí lokálně — staví ho GitHub Actions workflow
`.github/workflows/publish.yml` a pushuje do **GHCR**:
`ghcr.io/mostafacz/mujprojekt` (tag `latest` a `sha-<commit>`).

## Jednorázová příprava

```bash
export KUBECONFIG=~/.kube/config-sspu      # kubeconfig z Ranchere

# Secret se tajnými proměnnými vzniká přímo z lokálního .env, nikdy z manifestu.
# Skript vyhodí FASTAPI_ENV=development, sestaví DATABASE_URL na Service `db`
# a doplní FRONTEND_HOST na veřejnou doménu.
./k8s/create-secret.sh
```

## Aplikace

```bash
kubectl apply -k k8s/
kubectl -n mujprojekt rollout status deployment/backend
kubectl -n mujprojekt rollout status deployment/postgres
```

Ověření:

```bash
curl -i https://mujprojekt.kube.sspu-opava.cz/api/v1/utils/health-check/
```

## Provozní poznámky

- **`imagePullPolicy: Always`** + tag `latest` = nový commit se po restartu `kubectl rollout restart deployment/backend` projeví. Určitější je pinovat `sha-<commit>`.
- **Migrace** běží v initContaineru `migrate` vždy před startem backendu. Kdyby selhaly, backend se nespustí a je to vidět v `kubectl -n mujprojekt describe pod <pod>`.
- **Záloha dat**: `kubectl -n mujprojekt exec deploy/postgres -- pg_dump -U postgres -d app > zaloha.sql`
- **Secret** se nikdy neukazuje v manifestu ani v Gitu. Když se mění, `kubectl create secret ... --dry-run=client -o yaml | kubectl apply -f -` ho přepíše.
