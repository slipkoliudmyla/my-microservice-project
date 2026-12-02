# Lesson 8-9 — CI/CD: Jenkins + Helm + Terraform + Argo CD

Повний конвеєр доставлення Django-застосунку в Kubernetes (EKS) без ручних кроків:

1. **Jenkins** (встановлений Terraform-ом через Helm) збирає Docker-образ з `django/Dockerfile` за допомогою **Kaniko**;
2. пушить образ в **Amazon ECR** (права — через IAM-роль для сервіс-акаунта, IRSA);
3. оновлює `image.repository` і `image.tag` у `charts/django-app/values.yaml` і пушить коміт у Git;
4. **Argo CD** бачить новий коміт і синхронізує застосунок у кластері.

## Схема CI/CD

```
 git push (код Django)
        │
        ▼
┌──────────────────────────── EKS: namespace jenkins ────────────────────────────┐
│ Jenkins (Helm + JCasC)  ──pollSCM кожні 2 хв──►  pipeline goit-django-docker   │
│                                                  (lesson-8-9/Jenkinsfile)       │
│   Pod-агент:                                                                     │
│   ├─ kaniko: build django/Dockerfile ──push──► Amazon ECR  lesson-8-9-django:v1.0.N
│   └─ git:    sed tag: v1.0.N у charts/django-app/values.yaml ──push──► GitHub   │
└──────────────────────────────────────────────────────────────────────────────┘
                                                                     │
                                                                     ▼
┌──────────────────────────── EKS: namespace argocd ─────────────────────────────┐
│ Argo CD Application django-app  ◄── стежить за гілкою lesson-8-9              │
│   automated sync (prune + selfHeal) ──► helm template charts/django-app        │
└──────────────────────────────────────────────────────────────────────────────┘
                                                                     │
                                                                     ▼
            namespace default: Deployment (образ з ECR) · Service LoadBalancer
                               ConfigMap · HPA 2–6 подів · PostgreSQL
```

## Структура проєкту

```
lesson-8-9/
├── main.tf                  # Провайдери (aws, helm, kubernetes) і всі модулі
├── variables.tf             # Репозиторій, гілка, логін і токен GitHub
├── terraform.tfvars.example # Приклад файлу з токеном (сам terraform.tfvars — у .gitignore)
├── backend.tf               # Бекенд для стейтів (S3 + DynamoDB)
├── outputs.tf               # Загальні виводи ресурсів
├── Jenkinsfile              # CI-pipeline: Kaniko → ECR → оновлення тегу в Git
├── modules/
│   ├── s3-backend/          # S3-бакет і таблиця DynamoDB
│   ├── vpc/                 # VPC, підмережі, IGW, NAT
│   ├── ecr/                 # ECR-репозиторій lesson-8-9-django
│   ├── eks/
│   │   ├── eks.tf                # Кластер, ноди, metrics-server
│   │   ├── aws_ebs_csi_driver.tf # OIDC-провайдер + EBS CSI Driver (диски для PVC)
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── jenkins/
│   │   ├── jenkins.tf       # StorageClass, IRSA-роль для ECR, сервіс-акаунт, Helm release
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── values.yaml      # Конфігурація Jenkins + JCasC (креденшели, змінні, pipeline-джоба)
│   │   └── outputs.tf
│   └── argo_cd/
│       ├── argo_cd.tf       # Helm release Argo CD + Helm release з Applications
│       ├── variables.tf
│       ├── providers.tf
│       ├── values.yaml      # Argo CD server через LoadBalancer
│       ├── outputs.tf
│       └── charts/          # Helm-чарт для Argo CD Applications
│           ├── Chart.yaml
│           ├── values.yaml  # Список applications, repositories
│           └── templates/
│               ├── application.yaml
│               └── repository.yaml
├── charts/
│   └── django-app/          # Чарт застосунку з lesson-7 (Deployment, Service, ConfigMap, HPA)
└── django/                  # Django-застосунок і Dockerfile
```

## Що створює Terraform

| Модуль | Ресурси |
|---|---|
| `eks` | Кластер `lesson-8-9-eks`, 2 ноди `t3.medium`, add-on `metrics-server`, OIDC-провайдер, add-on `aws-ebs-csi-driver` з IRSA-роллю |
| `ecr` | Репозиторій `lesson-8-9-django` |
| `jenkins` | StorageClass `ebs-sc` (gp3, за замовчуванням), namespace `jenkins`, IAM-роль `…-jenkins-kaniko-role` з правами push у ECR, сервіс-акаунт `jenkins-sa` з анотацією `eks.amazonaws.com/role-arn`, Helm release `jenkins` (чарт 5.8.27) |
| `argo_cd` | Helm release `argo-cd` (чарт 5.46.4) у namespace `argocd`, Helm release `argo-cd-apps` з Application `django-app` і Secret-репозиторієм |

Jenkins повністю налаштовується кодом (JCasC у `modules/jenkins/values.yaml`):

- **credentials** `github-token` — логін і PAT приходять у Jenkins як змінні середовища з `terraform.tfvars` (у файлах репозиторію токена немає);
- **глобальні змінні** `ECR_REGISTRY`, `ECR_REPOSITORY`, `CHART_REPO_URL`, `CHART_BRANCH` — Terraform підставляє реальні значення;
- **pipeline-джоба** `goit-django-docker` (Job DSL) — бере `lesson-8-9/Jenkinsfile` з гілки `lesson-8-9` і перевіряє нові коміти кожні 2 хвилини.

## Як застосувати Terraform

Потрібно: Terraform ≥ 1.5, AWS CLI (`aws configure`), kubectl, Helm 3.

1. Створіть GitHub PAT (Settings → Developer settings → Fine-grained tokens) з доступом до `my-microservice-project` і правом **Contents: Read and write**.
2. Заповніть змінні:
   ```bash
   cd lesson-8-9
   cp terraform.tfvars.example terraform.tfvars   # впишіть github_username і github_token
   ```
3. Перший запуск (бакета для стейту ще немає) — закоментуйте блок `backend "s3"` у `backend.tf`, потім:
   ```bash
   terraform init
   # Спочатку мережа, ECR і кластер: провайдерам helm/kubernetes потрібен уже готовий кластер
   terraform apply -target=module.s3_backend -target=module.vpc -target=module.ecr -target=module.eks
   # Потім усе інше: Jenkins і Argo CD
   terraform apply
   ```
4. Розкоментуйте `backend.tf` і перенесіть стейт у S3: `terraform init -migrate-state`.
5. Підключіть kubectl:
   ```bash
   aws eks update-kubeconfig --region us-west-2 --name lesson-8-9-eks
   kubectl get pods -n jenkins
   kubectl get pods -n argocd
   ```

## Як перевірити Jenkins job

```bash
# Адреса Jenkins (LoadBalancer) і пароль admin
kubectl -n jenkins get svc jenkins -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
kubectl -n jenkins get secret jenkins -o jsonpath='{.data.jenkins-admin-password}' | base64 -d
```

1. Відкрийте `http://<адреса Jenkins>` і увійдіть як `admin`.
2. На головній сторінці є джоба **goit-django-docker** (створена JCasC, без кліків). Натисніть **Build Now** — або зробіть будь-який коміт у `lesson-8-9/django/`, і Jenkins запустить збірку сам протягом 2 хвилин.
3. У **Console Output** мають пройти обидві стадії:
   - `Build & Push Docker Image` — Kaniko пушить `…/lesson-8-9-django:v1.0.<номер збірки>`;
   - `Update Chart Tag in Git` — коміт `Update image tag to v1.0.<N> [skip ci]` у гілці `lesson-8-9`.
4. Перевірка в AWS і Git:
   ```bash
   aws ecr list-images --repository-name lesson-8-9-django --region us-west-2
   git pull && grep -A2 "^image:" lesson-8-9/charts/django-app/values.yaml
   ```

Коміти самого Jenkins мають позначку `[skip ci]`: Jenkinsfile пропускає стадії для них, тому нескінченного циклу збірок не буде.

## Як побачити результат в Argo CD

```bash
kubectl -n argocd get svc argo-cd-argocd-server -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

1. Відкрийте `https://<адреса Argo CD>` (сертифікат самопідписаний — підтвердіть перехід), логін `admin`.
2. Застосунок **django-app**: статуси **Synced** і **Healthy**, дерево ресурсів — ConfigMap, Service, Deployment → ReplicaSet → Pod, HPA, PostgreSQL.
3. Після кожної збірки Jenkins у вкладці **History and rollback** з'являється нова ревізія з тегом `v1.0.<N>`.
4. Перевірка з терміналу:
   ```bash
   kubectl get applications -n argocd
   kubectl get deploy django-django -o jsonpath='{.spec.template.spec.containers[0].image}'
   kubectl get svc django-django          # EXTERNAL-IP застосунку
   curl http://<EXTERNAL-IP>/health/       # {"database": "ok"}
   ```

> До першої збірки Jenkins у `values.yaml` стоїть тимчасова адреса образу, тому под Django буде в `ImagePullBackOff`. Це очікувано: після першого запуску pipeline Argo CD сам розгорне правильний образ.

## Видалення ресурсів

EKS, NAT Gateway і LoadBalancer-и (Jenkins, Argo CD, Django) коштують грошей щогодини:

```bash
kubectl -n argocd delete application django-app   # прибирає LoadBalancer застосунку
terraform destroy
```

`terraform destroy` видаляє і S3-бакет зі стейтом, тож наступного разу знову почніть із кроку «Перший запуск».
