# Asks for the GitHub token (shown as * while you paste it), then pushes this
# repository with scripts/push-github.sh in WSL. The token is not saved.
$secure = Read-Host 'Lipeste tokenul (Ctrl+V sau click dreapta), apoi apasa Enter' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $env:GH_TOKEN = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    $env:WSLENV = 'GH_TOKEN'
    wsl -d Ubuntu-24.04 -u root -- bash /mnt/c/Users/spiritoflag/Desktop/claude/scripts/push-github.sh
    if ($LASTEXITCODE -eq 0) { Write-Host 'Gata: codul e pe GitHub.' } else { Write-Host 'Trimiterea nu a reusit (vezi mesajul de mai sus).' }
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
    Remove-Item Env:WSLENV -ErrorAction SilentlyContinue
}
