param([Parameter(Mandatory=$true)][string]$Message)
Set-Location F:\SDP_4
$branch = git branch --show-current
if ($branch -eq "main") { Write-Host "STOP: you are on main. Create a branch first."; return }
Push-Location backend; .\venv\Scripts\pytest.exe; $t = $LASTEXITCODE; Pop-Location
Push-Location mobile; flutter analyze; $f = $LASTEXITCODE; Pop-Location
if ($t -ne 0 -or $f -ne 0) { Write-Host "STOP: pytest or analyze failed. Paste the output."; return }
git add -A
$bad = git diff --cached --name-only | Select-String -Pattern '(^|/)\.env|\.pem$|\.key$|secret|credentials'
if ($bad) { git reset | Out-Null; Write-Host "STOP: possible secret file staged:"; $bad; return }
git commit -m $Message
git checkout main
git merge $branch
git push origin main
git status --short
git log --oneline -3
