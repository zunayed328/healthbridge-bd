# Azure backend deployment

This deployment targets Azure Container Apps, Azure Database for PostgreSQL Flexible Server with PostGIS, and an internal Redis container app. Keep all regional resources in one region. Start with `centralindia`; if a service is unavailable or quota-blocked, retry the whole deployment in this order: `indiasouthcentral`, `eastasia`, `koreacentral`, `malaysiawest`. Do not split the app across regions.

The small Burstable database and Consumption apps suit a student demo, not a high-availability production service. The PostgreSQL firewall example below allows Azure-hosted services broadly. Use private networking and a restricted firewall before connecting sensitive or real user data.

## Backend environment variable names

Required at runtime:

- `SECRET_KEY`
- `DATABASE_URL`
- `DATABASE_SYNC_URL`

Other names declared by backend settings:

- `APP_NAME`
- `APP_VERSION`
- `DEBUG`
- `REDIS_URL`
- `SEED_DEMO_DATA`
- `FIREBASE_PROJECT_ID`
- `FIREBASE_CREDENTIALS_PATH`
- `ALLOWED_ORIGINS`
- `CORS_ORIGINS`

The app currently uses `CORS_ORIGINS`; `ALLOWED_ORIGINS` and the Firebase settings are retained configuration fields but are not consumed by current routes. `ADMIN_EMAIL` is only an optional input to the one-off admin script, not a runtime setting.

## Provisioning with Azure CLI in PowerShell 5.1

Use an Azure CLI installation with the Container Apps extension. The subscription providers `Microsoft.App`, `Microsoft.DBforPostgreSQL`, `Microsoft.ContainerRegistry`, and `Microsoft.OperationalInsights` should be registered before provisioning.

The commands create unique resource names and use one location variable:

```powershell
$location = "centralindia"
$suffix = [Guid]::NewGuid().ToString("N").Substring(0, 8)
$resourceGroup = "hb-$suffix"
$postgresServer = "hbpg$suffix"
$registry = "hbacr$suffix"
$logWorkspace = "hblogs$suffix"
$containerEnvironment = "hbenv$suffix"
$apiApp = "hb-api-$suffix"
$redisApp = "hb-redis-$suffix"
$postgresAdmin = "hbadmin"
$databaseName = "healthbridge"

az group create --name $resourceGroup --location $location
```

For a student demo, create the smallest Burstable PostgreSQL option, Basic registry, and short-retention log workspace:

```powershell
$postgresPasswordSecure = Read-Host "PostgreSQL administrator password" -AsSecureString
$passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($postgresPasswordSecure)
try {
    $postgresPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
    az postgres flexible-server create `
        --resource-group $resourceGroup `
        --name $postgresServer `
        --location $location `
        --version 16 `
        --tier Burstable `
        --sku-name Standard_B1ms `
        --storage-size 32 `
        --backup-retention 7 `
        --admin-user $postgresAdmin `
        --admin-password $postgresPassword `
        --public-access 0.0.0.0
}
finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer)
    $postgresPassword = $null
    $postgresPasswordSecure.Dispose()
}

az postgres flexible-server db create `
    --resource-group $resourceGroup `
    --server-name $postgresServer `
    --database-name $databaseName

az acr create `
    --resource-group $resourceGroup `
    --name $registry `
    --location $location `
    --sku Basic `
    --admin-enabled false

az monitor log-analytics workspace create `
    --resource-group $resourceGroup `
    --workspace-name $logWorkspace `
    --location $location `
    --retention-time 30

$workspaceId = az monitor log-analytics workspace show `
    --resource-group $resourceGroup `
    --workspace-name $logWorkspace `
    --query customerId `
    --output tsv
$workspaceKeys = az monitor log-analytics workspace get-shared-keys `
    --resource-group $resourceGroup `
    --workspace-name $logWorkspace | ConvertFrom-Json
$workspaceKey = $workspaceKeys.primarySharedKey

az containerapp env create `
    --name $containerEnvironment `
    --resource-group $resourceGroup `
    --location $location `
    --logs-workspace-id $workspaceId `
    --logs-workspace-key $workspaceKey
$workspaceKey = $null
$workspaceKeys = $null
```

### Enable PostGIS

Allow-list the extension on the Flexible Server, then create it in the application database:

```powershell
az postgres flexible-server parameter set `
    --resource-group $resourceGroup `
    --server-name $postgresServer `
    --name azure.extensions `
    --value postgis
```

If Azure reports that the parameter requires a restart, restart the server before continuing:

```powershell
az postgres flexible-server restart --resource-group $resourceGroup --name $postgresServer
```

Connect with `psql` (for example, from Azure Cloud Shell) and enter the administrator password only at its hidden prompt:

```powershell
$postgresHost = az postgres flexible-server show `
    --resource-group $resourceGroup `
    --name $postgresServer `
    --query fullyQualifiedDomainName `
    --output tsv
$env:PGSSLMODE = "require"
psql --host $postgresHost --username $postgresAdmin --dbname $databaseName --password
```

In the `psql` session, run:

```sql
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE ROLE hbapp LOGIN;
\password hbapp
GRANT CONNECT, CREATE ON DATABASE healthbridge TO hbapp;
GRANT USAGE, CREATE ON SCHEMA public TO hbapp;
```

The `\password` command prompts without echoing the application user's password. Exit `psql`, then clear the session-only SSL variable:

```powershell
Remove-Item Env:PGSSLMODE
```

### Create internal Redis and the API app

Redis is private to the Container Apps environment and is intended only as an ephemeral cache. It is not a persistent data store. Its listener is exposed only through internal Container Apps ingress; do not make this app externally accessible or use it for sensitive data.

```powershell
az containerapp create `
    --name $redisApp `
    --resource-group $resourceGroup `
    --environment $containerEnvironment `
    --image redis:7-alpine `
    --command redis-server `
    --args "--bind 0.0.0.0 --protected-mode no" `
    --target-port 6379 `
    --exposed-port 6379 `
    --transport tcp `
    --ingress internal `
    --min-replicas 1 `
    --max-replicas 1 `
    --cpu 0.25 `
    --memory 0.5Gi

$redisHost = az containerapp show `
    --name $redisApp `
    --resource-group $resourceGroup `
    --query properties.configuration.ingress.fqdn `
    --output tsv

az acr build `
    --registry $registry `
    --image healthbridge-api:bootstrap `
    --file Dockerfile `
    backend

$acrId = az acr show --name $registry --resource-group $resourceGroup --query id --output tsv
az containerapp create `
    --name $apiApp `
    --resource-group $resourceGroup `
    --environment $containerEnvironment `
    --image mcr.microsoft.com/azuredocs/containerapps-helloworld:latest `
    --min-replicas 1 `
    --max-replicas 1 `
    --cpu 0.25 `
    --memory 0.5Gi

az containerapp identity assign `
    --name $apiApp `
    --resource-group $resourceGroup `
    --system-assigned
$apiPrincipalId = az containerapp show `
    --name $apiApp `
    --resource-group $resourceGroup `
    --query identity.principalId `
    --output tsv
az role assignment create `
    --assignee-object-id $apiPrincipalId `
    --assignee-principal-type ServicePrincipal `
    --role AcrPull `
    --scope $acrId
az containerapp registry set `
    --name $apiApp `
    --resource-group $resourceGroup `
    --server "$registry.azurecr.io" `
    --identity system
```

Prepare the application secrets in memory. Enter database URLs using the async SQLAlchemy driver for `DATABASE_URL` and the synchronous psycopg2 driver for `DATABASE_SYNC_URL`; require TLS for both. Do not echo, save, or paste these values into a file.

```powershell
function Read-SecretText([string]$Prompt) {
    $secureValue = Read-Host $Prompt -AsSecureString
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureValue)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
        $secureValue.Dispose()
    }
}

$randomBytes = New-Object byte[] 64
$randomGenerator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$randomGenerator.GetBytes($randomBytes)
$secretKey = [Convert]::ToBase64String($randomBytes)
$randomGenerator.Dispose()
$asyncDatabaseUrl = Read-SecretText "DATABASE_URL"
$syncDatabaseUrl = Read-SecretText "DATABASE_SYNC_URL"
$redisUrl = Read-SecretText "REDIS_URL for the internal Redis host"
$corsOrigins = Read-Host "CORS_ORIGINS for the browser client"

az containerapp secret set `
    --name $apiApp `
    --resource-group $resourceGroup `
    --secrets `
        "secret-key=$secretKey" `
        "database-url=$asyncDatabaseUrl" `
        "database-sync-url=$syncDatabaseUrl" `
        "redis-url=$redisUrl"

az containerapp update `
    --name $apiApp `
    --resource-group $resourceGroup `
    --set-env-vars `
        "SECRET_KEY=secretref:secret-key" `
        "DATABASE_URL=secretref:database-url" `
        "DATABASE_SYNC_URL=secretref:database-sync-url" `
        "REDIS_URL=secretref:redis-url" `
        "CORS_ORIGINS=$corsOrigins" `
    --min-replicas 1 `
    --max-replicas 1

$secretKey = $null
$asyncDatabaseUrl = $null
$syncDatabaseUrl = $null
$redisUrl = $null
$randomBytes = $null

az containerapp update `
    --name $apiApp `
    --resource-group $resourceGroup `
    --image "$registry.azurecr.io/healthbridge-api:bootstrap"
az containerapp ingress enable `
    --name $apiApp `
    --resource-group $resourceGroup `
    --type external `
    --target-port 8000

$apiHost = az containerapp show `
    --name $apiApp `
    --resource-group $resourceGroup `
    --query properties.configuration.ingress.fqdn `
    --output tsv
```

The API container runs Alembic migrations before starting Uvicorn. Demo catalog seeders are disabled by default; only the roles needed for authorization are seeded automatically. Set `SEED_DEMO_DATA` only for an isolated demo deployment. Seeded API records are labelled `Sample data`.

The example's PostgreSQL `0.0.0.0` access rule permits Azure-hosted services broadly; it is not an app-specific firewall rule. Use private networking for real data. The Container Apps Redis ingress remains internal.

## GitHub Actions deployment

The workflow runs on pushes to `main` that change `backend/**` or the workflow itself. Configure an Entra application with a federated credential whose subject is `repo:<OWNER>/<REPO>:ref:refs/heads/main`, issuer `https://token.actions.githubusercontent.com`, and audience `api://AzureADTokenExchange`. Grant its service principal `AcrPush` on the registry and `Contributor` on only the backend Container App. The Container App's managed identity needs `AcrPull` on the registry.

Create the application and its federated credential with PowerShell/Azure CLI. Replace only the repository owner and repository name in the subject:

```powershell
$deploymentApp = az ad app create --display-name "healthbridge-github-deploy" | ConvertFrom-Json
$deploymentPrincipal = az ad sp create --id $deploymentApp.appId | ConvertFrom-Json
$federatedCredential = @{
    name = "github-main"
    issuer = "https://token.actions.githubusercontent.com"
    subject = "repo:<OWNER>/<REPO>:ref:refs/heads/main"
    audiences = @("api://AzureADTokenExchange")
} | ConvertTo-Json -Compress
az ad app federated-credential create `
    --id $deploymentApp.id `
    --parameters $federatedCredential

$containerAppId = az containerapp show `
    --name $apiApp `
    --resource-group $resourceGroup `
    --query id `
    --output tsv
az role assignment create `
    --assignee-object-id $deploymentPrincipal.id `
    --assignee-principal-type ServicePrincipal `
    --role Contributor `
    --scope $containerAppId
az role assignment create `
    --assignee-object-id $deploymentPrincipal.id `
    --assignee-principal-type ServicePrincipal `
    --role AcrPush `
    --scope $acrId

$tenantId = az account show --query tenantId --output tsv
$subscriptionId = az account show --query id --output tsv
```

Add these GitHub Actions secret names (store identifiers as repository secrets too, as consumed by the workflow):

- `AZURE_CLIENT_ID`
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`
- `AZURE_RESOURCE_GROUP`
- `AZURE_ACR_NAME`
- `AZURE_CONTAINER_APP_NAME`

The workflow uses OIDC; do not create or store a long-lived Azure client secret.

## Cost control

- Use the Burstable `Standard_B1ms` PostgreSQL tier, minimum storage, no high availability, Basic ACR, one `0.25` CPU / `0.5Gi` Container Apps replica, and a short Log Analytics retention period.
- When idle, scale both apps to zero before stopping PostgreSQL:

```powershell
az containerapp update --name $apiApp --resource-group $resourceGroup --min-replicas 0
az containerapp update --name $redisApp --resource-group $resourceGroup --min-replicas 0
az postgres flexible-server stop --resource-group $resourceGroup --name $postgresServer
```

- Resume by starting PostgreSQL first, then restore one minimum replica for the API and Redis. PostgreSQL storage, backups, registry storage, and some monitoring costs continue while compute is stopped; a stopped PostgreSQL server can automatically start after the platform's stop limit.
- Set a budget and alerts in Azure Cost Management, and review actual costs regularly. Verify current regional pricing and student-credit eligibility before provisioning.

## Create the first admin

The startup seeders create role rows only, never an administrator account. For the first account, use the existing one-off script from an interactive Container Apps exec session. Leave `ADMIN_EMAIL` unset if you want the script to prompt for email; the password uses a hidden runtime prompt and the script rejects fewer than 12 characters.

```powershell
az containerapp exec `
    --name $apiApp `
    --resource-group $resourceGroup `
    --command "python scripts/create_admin.py"
```

Never pass a password as a command argument or put it in a file, repository secret, workflow, shell transcript, or container image.
