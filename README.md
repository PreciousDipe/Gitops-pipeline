# GitOps Pipeline from Commit to Production

[![deploy to staging](https://github.com/PreciousDipe/Gitops-pipeline/actions/workflows/staging-deploy.yaml/badge.svg)](https://github.com/PreciousDipe/Gitops-pipeline/actions/workflows/staging-deploy.yaml)
[![Promote to production](https://github.com/PreciousDipe/Gitops-pipeline/actions/workflows/production-deploy.yaml/badge.svg)](https://github.com/PreciousDipe/Gitops-pipeline/actions/workflows/production-deploy.yaml)

A GitOps pipeline that deploys an application to staging and production with Argo CD. Argo CD watches the repo and deploys to an EKS cluster. Staging syncs automatically, and production needs a manual sync.

All pipeline runs: [GitHub Actions](https://github.com/PreciousDipe/Gitops-pipeline/actions)

---

## Workflow diagram

![GitOps pipeline](images/pipeline.png)

---

## How the workflow works

- When code is pushed to the `staging` branch, GitHub Actions tests and builds the app, pushes the image to Amazon ECR tagged with the commit SHA, and writes that tag into the staging config.
- If the push changes the infrastructure, Terraform runs first and applies the change after approval. The image is only pushed once Terraform succeeds.
- GitHub Actions signs in to AWS with OIDC, and every secret comes from GitHub Secrets, so no credentials are stored in the repo.
- The config uses Kustomize: the base is production, and the staging overlay changes only the namespace, the replica count, the resources and the image tag.
- Argo CD Image Updater also watches ECR for new tags and writes them to the staging config, as a backup to the pipeline.
- GitHub notifies Argo CD through a webhook, and Argo CD reads the repo through a GitHub App that only has access to this repo.
- One ApplicationSet creates both apps. Staging syncs automatically with self-heal and prune, so the new version is live within seconds of the tag commit.
- Production is promoted by running the **Promote to production** workflow with a tag. After approval, it writes the tag into the production config. Argo CD then shows production as OutOfSync, and it stays on the old version until someone syncs it manually.
- Only the `release-manager` account can sync production. The `developer` account can only sync staging, and the repo owner signs in to Argo CD with GitHub.
- A manual `kubectl` change in staging is reverted by self-heal. In production the change stays, and Argo CD marks it OutOfSync.
- A rollback is a `git revert` of the commit that changed the tag. Staging rolls back by itself, and production rolls back on its next manual sync.
- Argo CD sends an email when a sync succeeds or fails.
- Vault runs in the cluster, and External Secrets Operator is connected to it to pull secrets into Kubernetes.

---

## Evidence

- A code push triggers the pipeline, which builds the image and updates the config: [staging run](https://github.com/PreciousDipe/Gitops-pipeline/actions/runs/49387693196) → [staging: deploy 15da02b](https://github.com/PreciousDipe/Gitops-pipeline/commit/1b261b43e32d53f0f954b49d02f54637f362f7a7)

![staging pipeline run](images/ci-run.png)

- Both apps are created by the ApplicationSet. Staging deploys `config/overlays/staging` and production deploys `config/base`, both Synced and Healthy.

![Argo CD apps](images/argocd-apps.png)

- Staging deploys automatically: it synced to `staging: deploy 15da02b` with no manual action.

![staging synced](images/staging-synced.png)

- Production is promoted, then synced manually: [promote run](https://github.com/PreciousDipe/Gitops-pipeline/actions/runs/49399605405) → [production: promote 15da02b](https://github.com/PreciousDipe/Gitops-pipeline/commit/d167a68294acdb58ab93269d96a82dbb804589a1)

Production after the manual sync, running `production: promote 15da02b`:

![production synced](images/production-synced.png)

- A manual change is reverted by self-heal: `kubectl -n staging scale deployment backend-app --replicas=5`

![self-heal](images/self-heal.gif)

- A rollback through git revert: production was promoted to `295f25e` in [production: promote 295f25e](https://github.com/PreciousDipe/Gitops-pipeline/commit/f032b1efc9ce1a5717b9f944327c39331be4c117), then rolled back to `15da02b` by [Revert "production: promote 295f25e"](https://github.com/PreciousDipe/Gitops-pipeline/commit/eccd2a1).

- An email is sent for every sync, for staging and production.

![staging sync email](images/email-staging.png)
![production sync email](images/email-production.png)

- Vault running in the cluster.

![vault](images/vault-ui.png)

---

## Run it from scratch

The variables Terraform needs are listed in [terraform.yaml](.github/workflows/terraform.yaml). Export them, then:

```bash
git clone https://github.com/PreciousDipe/Gitops-pipeline.git
cd Gitops-pipeline
git checkout staging
bash bash/terraform-tfvars.sh

cd infrastructure
terraform init
terraform apply -auto-approve
terraform output
```

---

## Cleanup

```bash
cd infrastructure
terraform destroy -auto-approve
```
