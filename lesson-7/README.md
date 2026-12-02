# Lesson 7 — Kubernetes (EKS), ECR і Helm

Terraform створює в AWS (регіон `us-west-2`) кластер Kubernetes у тій самій VPC, що й у lesson-5, і ECR-репозиторій для образу Django. Застосунок розгортається в кластері Helm-чартом `charts/django-app`.

| Що | Де |
|---|---|
| S3 + DynamoDB для стейту | `modules/s3-backend` |
| VPC (3 публічні + 3 приватні підмережі, IGW, NAT) | `modules/vpc` |
| ECR-репозиторій `lesson-7-django` | `modules/ecr` |
| EKS-кластер `lesson-7-eks` + група нод + metrics-server | `modules/eks` |
| Helm-чарт: Deployment, Service, ConfigMap, HPA | `charts/django-app` |
| Django-застосунок з теми 4 (Dockerfile) | `django/` |

## Структура проєкту

```
lesson-7/
├── main.tf                  # Провайдер AWS і підключення модулів
├── backend.tf               # Бекенд для стейтів (S3 + DynamoDB)
├── outputs.tf               # Загальні виводи ресурсів
├── modules/
│   ├── s3-backend/          # S3-бакет і таблиця DynamoDB
│   ├── vpc/                 # Мережа (підмережі мають теги для EKS LoadBalancer)
│   ├── ecr/                 # Репозиторій Docker-образів
│   └── eks/                 # Кластер Kubernetes
│       ├── eks.tf           # IAM-ролі, кластер, група нод, add-on metrics-server
│       ├── variables.tf
│       └── outputs.tf
├── charts/
│   └── django-app/
│       ├── templates/
│       │   ├── deployment.yaml   # Django з образом з ECR, envFrom → ConfigMap
│       │   ├── service.yaml      # Service типу LoadBalancer
│       │   ├── configmap.yaml    # Змінні середовища з теми 4
│       │   ├── hpa.yaml          # Автомасштабування 2–6 подів при CPU > 70%
│       │   ├── postgres.yaml     # PostgreSQL для Django (як сервіс db у Docker Compose)
│       │   ├── ingress.yaml      # Бонус: Ingress + TLS (вимкнено за замовчуванням)
│       │   └── _helpers.tpl      # Спільні назви й мітки
│       ├── Chart.yaml
│       └── values.yaml           # Образ, сервіс, конфігурація, autoscaler
├── django/                  # Django-застосунок і Dockerfile з теми 4
└── README.md
```

## Модуль `eks`

- `aws_iam_role.cluster` + `AmazonEKSClusterPolicy` — роль, від імені якої EKS керує кластером;
- `aws_eks_cluster.eks` — кластер `lesson-7-eks` (Kubernetes 1.33) у підмережах нашої VPC; публічний endpoint для `kubectl`, той, хто створив кластер, одразу має права адміністратора;
- `aws_iam_role.nodes` + три політики (`AmazonEKSWorkerNodePolicy`, `AmazonEKS_CNI_Policy`, `AmazonEC2ContainerRegistryReadOnly`) — ноди можуть працювати в кластері й тягнути образи з ECR;
- `aws_eks_node_group.main` — 2 ноди `t3.medium` у приватних підмережах (масштабування 2–3);
- `aws_eks_addon.metrics_server` — збирає метрики CPU, без яких HPA не працює.

Outputs: `eks_cluster_name`, `eks_cluster_endpoint`, `kubeconfig_command`.

## Модуль `ecr`

- `aws_ecr_repository` `lesson-7-django` зі скануванням образів під час push;
- політика доступу: push/pull лише для власного AWS-акаунта.

Output: `ecr_repository_url`.

## Helm-чарт `django-app`

| Ресурс | Що робить |
|---|---|
| Deployment | Запускає Django з образу `image.repository:image.tag`; усі змінні беруться з ConfigMap через `envFrom`; readiness-перевірка на `/health/` |
| Service | Тип `LoadBalancer`: AWS створює балансувальник із публічною адресою, порт 80 → 8000 |
| ConfigMap | Змінні з `docker-compose.yml` теми 4: `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_PORT`, `POSTGRES_HOST`, `DJANGO_SECRET_KEY`, а також `DJANGO_ALLOWED_HOSTS` |
| HPA | `minReplicas: 2`, `maxReplicas: 6`, ціль — 70% CPU |
| PostgreSQL | Deployment + Service `<реліз>-postgres` замість сервісу `db` з Docker Compose |

У `django/config/settings.py` єдина зміна відносно теми 4: `ALLOWED_HOSTS` читається зі змінної `DJANGO_ALLOWED_HOSTS`, бо в кластері запити приходять на адресу балансувальника, а не на `localhost`.

> Паролі в ConfigMap — навчальні значення з теми 4 (так вимагає завдання). У реальному проєкті їх варто тримати в Kubernetes Secret.

## Як запустити

Потрібно: Terraform ≥ 1.5, AWS CLI (`aws configure`), kubectl, Helm 3, Docker.

### 1. Інфраструктура (Terraform)

Перший запуск (бакета для стейту ще немає):

```bash
cd lesson-7
# 1) закоментуйте блок backend "s3" у backend.tf
terraform init
terraform plan
terraform apply          # кластер створюється ~15 хвилин
# 2) розкоментуйте backend.tf і перенесіть стейт у S3
terraform init -migrate-state
```

### 2. Доступ до кластера через kubectl

```bash
aws eks update-kubeconfig --region us-west-2 --name lesson-7-eks
kubectl get nodes        # дві ноди в статусі Ready
```

### 3. Завантаження Docker-образу Django в ECR

```bash
ECR_URL=$(terraform output -raw ecr_repository_url)
aws ecr get-login-password --region us-west-2 \
  | docker login --username AWS --password-stdin "${ECR_URL%%/*}"

# На Mac з Apple Silicon обов'язково --platform linux/amd64 (ноди EKS — x86)
docker build --platform linux/amd64 -t "$ECR_URL:v1.0.0" ./django
docker push "$ECR_URL:v1.0.0"

aws ecr list-images --repository-name lesson-7-django --region us-west-2
```

### 4. Розгортання Helm-чартом

```bash
helm install lesson7 ./charts/django-app \
  --set image.repository="$ECR_URL" \
  --set image.tag=v1.0.0

kubectl get pods,svc,hpa,configmap
```

Публічна адреса застосунку — колонка `EXTERNAL-IP` сервісу `lesson7-django` (DNS балансувальника з'являється за 2–3 хвилини):

```bash
kubectl get svc lesson7-django
curl http://<EXTERNAL-IP>/health/      # {"database": "ok"}
```

Оновлення після змін у чарті: `helm upgrade lesson7 ./charts/django-app --set image.repository="$ECR_URL" --set image.tag=v1.0.0`.

### 5. Перевірка ConfigMap і HPA

```bash
kubectl describe configmap lesson7-config
kubectl exec deploy/lesson7-django -- env | grep POSTGRES
kubectl get hpa lesson7-django            # TARGETS, напр. 2%/70%, MINPODS 2, MAXPODS 6
kubectl top pods                          # метрики від metrics-server
```

Навантажувальний тест (кількість подів зросте, коли CPU > 70%):

```bash
kubectl run load --rm -it --image=busybox --restart=Never -- \
  sh -c "while true; do wget -q -O- http://lesson7-django/ >/dev/null; done"
kubectl get hpa lesson7-django -w
```

### Бонус: Ingress + TLS (потрібен власний домен)

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo add jetstack https://charts.jetstack.io
helm repo update
helm install ingress-nginx ingress-nginx/ingress-nginx -n ingress-nginx --create-namespace
helm install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set crds.enabled=true
# створіть ClusterIssuer letsencrypt-prod, потім:
helm upgrade lesson7 ./charts/django-app --set image.repository="$ECR_URL" \
  --set ingress.enabled=true --set ingress.host=yourdomain.com --set service.type=ClusterIP
```

## Видалення ресурсів

EKS, NAT Gateway і LoadBalancer коштують грошей щогодини, тому після перевірки:

```bash
helm uninstall lesson7       # спершу видаляємо LoadBalancer, інакше VPC не видалиться
terraform destroy
```

`terraform destroy` видаляє і S3-бакет зі стейтом, тож перед наступним запуском знову виконайте кроки «Перший запуск».
