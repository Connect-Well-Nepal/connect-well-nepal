# Automatic website deployments

[GitHub Actions](https://github.com/Connect-Well-Nepal/connect-well-nepal/actions) builds Flutter web on each push to main, including merged pull requests. It checks the locked dependencies, analysis and tests before handing the website to a separate publishing job. The job deploys only Firebase Hosting in project `connect-well-nepal`. Android releases, backend functions, database rules, storage rules and DNS remain separate.

## One-time connection

1. Confirm [Firebase Hosting](https://console.firebase.google.com/project/connect-well-nepal/hosting) shows the intended project and default site `connect-well-nepal.web.app`. Complete the [backend and security checklist](AGORA_PRODUCTION_SETUP.md) before publishing the app for patients. Verify the configured Storage bucket and visits function URL. The first successful release replaces the default site's current files.
2. As the project administrator, review the commands below and run them once in [Google Cloud Shell](https://shell.cloud.google.com/?project=connect-well-nepal). They create a dedicated identity pool and a Hosting deployment account. The trust condition restricts access to this repository, organization, workflow and main branch. No private key is downloaded. If a resource already exists, inspect its configuration before reusing it. Allow time for new permissions to propagate.

```bash
(
set -euo pipefail
project=connect-well-nepal
number=$(gcloud projects describe "$project" --format='value(projectNumber)')
test "$number" = 85329111654
pool=cwn-hosting
account=github-hosting@$project.iam.gserviceaccount.com
gcloud services enable iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com firebasehosting.googleapis.com --project="$project"
gcloud iam service-accounts create github-hosting --project="$project" --display-name="GitHub web releases"
gcloud iam workload-identity-pools create "$pool" --location=global --project="$project"
gcloud iam workload-identity-pools providers create-oidc github \
  --project="$project" --location=global --workload-identity-pool="$pool" \
  --issuer-uri=https://token.actions.githubusercontent.com \
  --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id" \
  --attribute-condition="assertion.repository_owner_id=='251208397' && assertion.repository_id=='1121873205' && assertion.ref=='refs/heads/main' && assertion.workflow_ref=='Connect-Well-Nepal/connect-well-nepal/.github/workflows/firebase-hosting.yml@refs/heads/main'"
gcloud projects add-iam-policy-binding "$project" --member="serviceAccount:$account" \
  --role=roles/firebasehosting.admin --condition=None --quiet >/dev/null
gcloud iam service-accounts add-iam-policy-binding "$account" --project="$project" \
  --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/projects/$number/locations/global/workloadIdentityPools/$pool/attribute.repository_id/1121873205" >/dev/null
echo "GCP_WORKLOAD_IDENTITY_PROVIDER=projects/$number/locations/global/workloadIdentityPools/$pool/providers/github"
)
```

3. Create two [GitHub Actions repository variables](https://github.com/Connect-Well-Nepal/connect-well-nepal/settings/variables/actions). Choose **Variables** and then **New repository variable**.

| Name | Value |
| --- | --- |
| `GCP_WORKLOAD_IDENTITY_PROVIDER` | `projects/85329111654/locations/global/workloadIdentityPools/cwn-hosting/providers/github` |
| `FIREBASE_API_KEY` | Copy the web app's `apiKey` from [Firebase project settings](https://console.firebase.google.com/project/connect-well-nepal/settings/general), under Your apps → Web → SDK configuration. This client value will be in the public JavaScript bundle. |

Keep the Agora certificate and all server credentials out of these variables. Restrict who can merge into main and review any changes to the workflow.

## First deployment and verification

Merge the workflow into main after setup. If setup completes later, open [the deployment workflow](https://github.com/Connect-Well-Nepal/connect-well-nepal/actions/workflows/firebase-hosting.yml), select **Run workflow**, choose main and run it. Missing configuration stops the build before publishing. A stale commit fails the revision check before deployment.

A successful run verifies [revision.txt](https://connect-well-nepal.web.app/revision.txt) against the full Git commit ID. If a post-deploy check fails, inspect the release in Firebase Hosting. A failed check after publication does not automatically roll back the site. Use Hosting release history to roll back and revert the offending change on main.

## Custom domain

In Firebase Hosting select **Add custom domain** for `connectwellnepal.com`. Verify ownership and registration first. Apply the exact records Firebase gives you at the authoritative DNS provider. Use Namecheap Advanced DNS only if Namecheap hosts the DNS zone. Preserve unrelated records, especially email. Configure www separately if desired. After certificate provisioning, compare [the custom domain revision](https://connectwellnepal.com/revision.txt) with the Firebase release. Subsequent deployments update both addresses when they use the same Hosting site.
