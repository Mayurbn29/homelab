# First-time setup

Everything that has to exist *outside* this repo before the workflow can plan or apply anything: Azure (state + CI identity), Proxmox (API token), Tailscale (subnet router + CI identity), a Talos image schematic, and the GitHub environment that ties them together. Each part is one-time.

Parts 1–5 can be done in any order. Part 6 is the bring-up and needs all of them.

Nothing here produces a long-lived secret stored in GitHub except the Proxmox API token: Azure and Tailscale both trust GitHub's OIDC token directly.

Local tools:

```bash
brew install azure-cli hashicorp/tap/terraform terragrunt kubectl siderolabs/tap/talosctl
```

---

## 1. Azure: state storage and CI identity

```bash
az login
az account set --subscription "<subscription name or id>"

SUB=$(az account show --query id -o tsv)
TENANT=$(az account show --query tenantId -o tsv)
RG=rg-homelab-tfstate
SA=sthomelabtfstate        # globally unique, 3–24 lowercase letters/digits
LOC=centralindia           # any region
```

If you change `RG` or `SA`, update `deployment_storage_*` in [`config/homelab.yaml`](config/homelab.yaml).

**Storage account.** No public access, no shared keys (Entra ID auth only), versioning on so a broken state file can be rolled back:

```bash
az group create -n $RG -l $LOC
az storage account create -n $SA -g $RG -l $LOC \
  --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 \
  --allow-blob-public-access false --allow-shared-key-access false
az storage account blob-service-properties update -n $SA -g $RG --enable-versioning true
SA_ID=$(az storage account show -n $SA -g $RG --query id -o tsv)
```

**Your own data access.** Subscription Owner does *not* include reading blobs; local `terragrunt` runs need this:

```bash
az role assignment create --role "Storage Blob Data Contributor" --scope $SA_ID \
  --assignee "$(az ad signed-in-user show --query id -o tsv)"

# Role assignments take a few minutes to propagate. Retry if "not authorized".
az storage container create -n tfstate --account-name $SA --auth-mode login
```

**CI identity (OIDC).** An app registration that trusts only workflow runs in this repo's `homelab` environment:

```bash
APP_ID=$(az ad app create --display-name gh-homelab-terraform --query appId -o tsv)
az ad sp create --id $APP_ID

az ad app federated-credential create --id $APP_ID --parameters '{
  "name": "github-homelab-environment",
  "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:Mayurbn29/homelab:environment:homelab",
  "audiences": ["api://AzureADTokenExchange"]
}'

az role assignment create --assignee $APP_ID --role "Storage Blob Data Contributor" --scope $SA_ID

echo "ARM_CLIENT_ID=$APP_ID"; echo "ARM_TENANT_ID=$TENANT"; echo "ARM_SUBSCRIPTION_ID=$SUB"
```

Keep those three values for part 5. They're identifiers, not credentials.

**Check:** `cd terraform/resources/lxc-containers && terragrunt init` succeeds.

---

## 2. Proxmox: API token and import storage

Run on the Proxmox host (shell as root).

**User, role, token.** The privilege list is the one the `bpg/proxmox` provider documents:

```bash
pveum user add terraform@pve

pveum role add Terraform -privs "Realm.AllocateUser, VM.PowerMgmt, VM.GuestAgent.Unrestricted, Sys.Console, Sys.Audit, Sys.AccessNetwork, VM.Config.Cloudinit, VM.Replicate, Pool.Allocate, SDN.Audit, Realm.Allocate, SDN.Use, Mapping.Modify, VM.Config.Memory, VM.GuestAgent.FileSystemMgmt, VM.Allocate, SDN.Allocate, VM.Console, VM.Clone, VM.Backup, Datastore.AllocateTemplate, VM.Snapshot, VM.Config.Network, Sys.Incoming, Sys.Modify, VM.Snapshot.Rollback, VM.Config.Disk, Datastore.Allocate, VM.Config.CPU, VM.Config.CDROM, Group.Allocate, Datastore.Audit, VM.Migrate, VM.GuestAgent.FileWrite, Mapping.Use, Datastore.AllocateSpace, Sys.Syslog, VM.Config.Options, Pool.Audit, User.Modify, VM.Config.HWType, VM.Audit, Sys.PowerMgmt, VM.GuestAgent.Audit, Mapping.Audit, VM.GuestAgent.FileRead, Permissions.Modify"

pveum aclmod / -user terraform@pve -role Terraform

pveum user token add terraform@pve provider --privsep=0
```

The last command prints the token's secret once. `PROXMOX_VE_API_TOKEN` is `terraform@pve!provider=<that secret>`.

**Enable `Import` on the image datastore.** The Talos module downloads its image into the `import` content type so VMs can be created with `import_from` (pure API, no SSH). It's off by default. Datacenter → Storage → `local` → Edit → Content → add **Import**. Or from the shell, keeping whatever content types are already there:

```bash
grep -A3 "^dir: local" /etc/pve/storage.cfg     # note the current `content` line
pvesm set local --content <current list>,import
```

If Import isn't offered, the Proxmox version is too old for it.

**No SSH user is needed.** Nothing in this repo uses the provider features that SSH into the node (snippets, `source_file` disk imports, LXC `idmap`).

---

## 3. Tailscale: subnet router and CI identity

**Subnet router on the Proxmox host.** This is what lets the CI runner reach the Proxmox API *and* the cluster VMs, which only exist on the LAN:

```bash
curl -fsSL https://tailscale.com/install.sh | sh

echo 'net.ipv4.ip_forward = 1' > /etc/sysctl.d/99-tailscale.conf
sysctl -p /etc/sysctl.d/99-tailscale.conf

tailscale up --advertise-routes=192.168.1.0/24
```

In the admin console: Machines → the Proxmox host → **Edit route settings** → approve `192.168.1.0/24`. Also **Disable key expiry** on it, or CI breaks when the node key expires.

**Access policy.** Add the tag and limit CI to the ports it needs (Proxmox API, Talos API, Kubernetes API). Replace `<proxmox-ip>`. `192.168.1.64/28` covers `.64–.79`, which includes the node IPs in `config/homelab.yaml`.

```jsonc
"tagOwners": {
  "tag:ci": ["autogroup:admin"]
},
"acls": [
  // ...existing rules...
  { "action": "accept", "src": ["tag:ci"], "dst": ["<proxmox-ip>:8006"] },
  { "action": "accept", "src": ["tag:ci"], "dst": ["192.168.1.64/28:6443,50000"] }
]
```

If the policy is still the default allow-all, only `tagOwners` is required, but the narrower rules are worth having.

**CI identity (workload identity federation).** In the admin console under Settings → Trust credentials, create an OpenID Connect federated identity for GitHub with subject `repo:Mayurbn29/homelab:environment:homelab`, the writable **`auth_keys`** scope, and tag **`tag:ci`**. It gives a client ID and an audience, which are `TS_OAUTH_CLIENT_ID` and `TS_AUDIENCE` in part 5. (Console wording from Tailscale's docs at the time of writing. If it's moved, search their docs for "workload identity federation".)

---

## 4. Talos: image schematic

The schematic decides which system extensions are baked into the image. Changing it later means upgrading every node, so decide on storage first: Longhorn needs `iscsi-tools` and `util-linux-tools`.

```bash
cat > /tmp/schematic.yaml <<'EOF'
customization:
  systemExtensions:
    officialExtensions:
      - siderolabs/qemu-guest-agent
      # - siderolabs/iscsi-tools        # Longhorn
      # - siderolabs/util-linux-tools   # Longhorn
EOF

curl -s -X POST --data-binary @/tmp/schematic.yaml https://factory.talos.dev/schematics
# → {"id":"<64-char schematic id>"}
```

Put the ID in `talos.schematic_id` in [`config/homelab.yaml`](config/homelab.yaml). The same file always produces the same ID, so it's safe to re-run. ([factory.talos.dev](https://factory.talos.dev) does the same through a UI.)

Also decide the CNI before the first apply (Flannel, the Talos default, or Cilium). It's set in the machine config.

---

## 5. GitHub: environment, secrets, variable

```bash
gh api -X PUT repos/Mayurbn29/homelab/environments/homelab

# Azure (part 1)
gh secret set ARM_CLIENT_ID       --env homelab --body "<from part 1>"
gh secret set ARM_TENANT_ID       --env homelab --body "<from part 1>"
gh secret set ARM_SUBSCRIPTION_ID --env homelab --body "<from part 1>"

# Tailscale (part 3)
gh secret set TS_OAUTH_CLIENT_ID  --env homelab --body "<client id>"
gh secret set TS_AUDIENCE         --env homelab --body "<audience>"

# Proxmox (part 2). The LAN address works: CI reaches it through the subnet route.
gh secret set PROXMOX_VE_ENDPOINT  --env homelab --body "https://<proxmox-ip>:8006/"
gh secret set PROXMOX_VE_API_TOKEN --env homelab   # paste terraform@pve!provider=<secret> when prompted

# Proxmox's default certificate is self-signed
gh variable set PROXMOX_VE_INSECURE --env homelab --body "true"
```

Then in the browser: Settings → Environments → `homelab` → **Required reviewers** → add yourself, so every run waits for approval.

---

## 6. Bring-up

All from the Actions tab → *Terraform/Terragrunt - Proxmox Homelab* → Run workflow.

1. **Plan the cluster:** stack `talos-cluster`, *Plan only* ticked. This is the first test of everything above: OIDC to Azure, Tailscale, the Proxmox token.
2. **Apply the cluster:** same stack, *Plan only* unticked, `CreateOrUpdate`.
3. **Check it locally:**
   ```bash
   cd terraform/resources/talos-cluster
   mkdir -p ~/.talos ~/.kube
   terragrunt output -raw talosconfig > ~/.talos/homelab.config
   terragrunt output -raw kubeconfig  > ~/.kube/homelab.config
   talosctl --talosconfig ~/.talos/homelab.config health
   KUBECONFIG=~/.kube/homelab.config kubectl get nodes
   ```
   Locally you need to reach the node IPs: you're on the LAN, or on the tailnet with routes accepted.
4. **Plan, then apply, Argo CD:** stack `argocd-bootstrap`. It can't be planned before step 2, since it reads the cluster's credentials from `talos-cluster`'s outputs.
5. **Log in to Argo CD:** see the `argocd-bootstrap` section of [README.md](README.md).

Run `/journal` after each of these. The failures are the blog material.
