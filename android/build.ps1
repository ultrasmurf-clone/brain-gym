# Builds Brain Gym into an installable APK using the Android SDK build-tools directly.
# No Gradle, no internet, no Android Studio required.
#
#   powershell -ExecutionPolicy Bypass -File android\build.ps1
#
# Output: android\out\BrainGym.apk

$ErrorActionPreference = "Stop"

$root      = Split-Path -Parent $MyInvocation.MyCommand.Path
$appDir    = Join-Path $root "app"
$outDir    = Join-Path $root "out"
$workDir   = Join-Path $root "build"
$htmlSrc   = Join-Path (Split-Path -Parent $root) "index.html"
$minApi    = 26
$targetApi = 36

$sdk = if ($env:ANDROID_HOME) {
    $env:ANDROID_HOME
} elseif ($env:ANDROID_SDK_ROOT) {
    $env:ANDROID_SDK_ROOT
} else {
    "$env:LOCALAPPDATA\Android\Sdk"
}
$jdk = if ($env:JAVA_HOME) {
    $env:JAVA_HOME
} else {
    $javacOnPath = Get-Command javac.exe -ErrorAction SilentlyContinue
    if ($javacOnPath) {
        Split-Path -Parent (Split-Path -Parent $javacOnPath.Source)
    } else {
        "C:\Program Files\Microsoft\jdk-25.0.3.9-hotspot"
    }
}
$ks = if ($env:BRAIN_GYM_KEYSTORE_PATH) {
    $env:BRAIN_GYM_KEYSTORE_PATH
} else {
    Join-Path $root "braingym.keystore"
}
$storePass = $env:BRAIN_GYM_KEYSTORE_PASSWORD
$keyPass = if ($env:BRAIN_GYM_KEY_PASSWORD) { $env:BRAIN_GYM_KEY_PASSWORD } else { $storePass }
if (-not $storePass) {
    throw "Set BRAIN_GYM_KEYSTORE_PASSWORD before building. See android\README.md."
}
$env:BRAIN_GYM_RESOLVED_KEY_PASSWORD = $keyPass

# --- resolve tools -----------------------------------------------------------
if (-not (Test-Path "$sdk\build-tools")) { throw "Android SDK build-tools not found under $sdk" }
$btVer = if ($env:BRAIN_GYM_BUILD_TOOLS) {
    $env:BRAIN_GYM_BUILD_TOOLS
} else {
    Get-ChildItem "$sdk\build-tools" -Directory |
        Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
        Sort-Object { [version]$_.Name } -Descending |
        Select-Object -First 1 -ExpandProperty Name
}
if (-not $btVer -or -not (Test-Path "$sdk\build-tools\$btVer")) {
    throw "No usable Android SDK build-tools version found under $sdk\build-tools"
}
$bt    = "$sdk\build-tools\$btVer"

$platVer = "android-$targetApi"
$androidJar = "$sdk\platforms\$platVer\android.jar"
if (-not (Test-Path $androidJar)) {
    throw "Android platform $platVer is required but was not found under $sdk\platforms"
}

$aapt2    = "$bt\aapt2.exe"
$zipalign = "$bt\zipalign.exe"
$apksign  = "$bt\apksigner.bat"
$d8       = "$bt\d8.bat"
$javac    = "$jdk\bin\javac.exe"
$jar      = "$jdk\bin\jar.exe"
$keytool  = "$jdk\bin\keytool.exe"

foreach ($t in @($aapt2,$zipalign,$apksign,$d8,$javac,$jar,$keytool,$androidJar)) {
    if (-not (Test-Path $t)) { throw "Missing required tool: $t" }
}

Write-Host "build-tools $btVer | platform $platVer | JDK $(& $javac -version 2>&1)" -ForegroundColor Cyan

# --- clean -------------------------------------------------------------------
# Only the scratch dir is wiped. out/ keeps the last good APK until this build
# actually produces a signed, verified replacement.
$resolved = [System.IO.Path]::GetFullPath($workDir)
$rootPrefix = [System.IO.Path]::GetFullPath($root).TrimEnd('\') + '\'
if (-not $resolved.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to clean a path outside the Android project: $resolved"
}
if (Test-Path $workDir) { Remove-Item $workDir -Recurse -Force }
New-Item -ItemType Directory -Path $workDir | Out-Null
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
foreach ($d in @("compiled","gen","classes","dex","assets")) {
    New-Item -ItemType Directory -Path (Join-Path $workDir $d) -Force | Out-Null
}

# --- stage assets: the web app is the single source of truth -----------------
if (-not (Test-Path $htmlSrc)) { throw "index.html not found at $htmlSrc" }
Copy-Item $htmlSrc (Join-Path $workDir "assets\index.html") -Force
Write-Host "[1/7] staged index.html into assets" -ForegroundColor Green

# --- compile resources -------------------------------------------------------
& $aapt2 compile --dir "$appDir\res" -o "$workDir\compiled\res.zip"
if ($LASTEXITCODE -ne 0) { throw "aapt2 compile failed" }
Write-Host "[2/7] compiled resources" -ForegroundColor Green

# --- link resources into a base apk + generate R.java ------------------------
& $aapt2 link `
    -o "$workDir\base.apk" `
    -I $androidJar `
    --manifest "$appDir\AndroidManifest.xml" `
    -R "$workDir\compiled\res.zip" `
    -A "$workDir\assets" `
    --java "$workDir\gen" `
    --min-sdk-version $minApi `
    --target-sdk-version $targetApi `
    --auto-add-overlay
if ($LASTEXITCODE -ne 0) { throw "aapt2 link failed" }
Write-Host "[3/7] linked resources + assets" -ForegroundColor Green

# --- compile java ------------------------------------------------------------
$javaFiles = @(Get-ChildItem "$appDir\src" -Recurse -Filter *.java | ForEach-Object { $_.FullName })
$javaFiles += @(Get-ChildItem "$workDir\gen" -Recurse -Filter R.java | ForEach-Object { $_.FullName })
$srcList = Join-Path $workDir "sources.txt"
# javac @argfiles reject a BOM and need quoted paths (spaces in OneDrive path)
$quoted = $javaFiles | ForEach-Object { '"' + ($_ -replace '\\','/') + '"' }
[System.IO.File]::WriteAllLines($srcList, $quoted, (New-Object System.Text.UTF8Encoding($false)))

& $javac --release 8 -classpath $androidJar `
    -d "$workDir\classes" "@$srcList" -nowarn
if ($LASTEXITCODE -ne 0) { throw "javac failed" }
Write-Host "[4/7] compiled java ($($javaFiles.Count) files)" -ForegroundColor Green

# --- dex ---------------------------------------------------------------------
$classFiles = @(Get-ChildItem "$workDir\classes" -Recurse -Filter *.class | ForEach-Object { $_.FullName })
& $d8 --lib $androidJar --min-api $minApi --output "$workDir\dex" $classFiles
if ($LASTEXITCODE -ne 0) { throw "d8 failed" }
Write-Host "[5/7] dexed to classes.dex" -ForegroundColor Green

# --- package: insert classes.dex, then align ---------------------------------
Copy-Item "$workDir\base.apk" "$workDir\unsigned.apk" -Force
& $jar uf "$workDir\unsigned.apk" -C "$workDir\dex" classes.dex
if ($LASTEXITCODE -ne 0) { throw "adding classes.dex failed" }

& $zipalign -f -p 4 "$workDir\unsigned.apk" "$workDir\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw "zipalign failed" }
Write-Host "[6/7] packaged + aligned" -ForegroundColor Green

# --- sign --------------------------------------------------------------------
if (-not (Test-Path $ks)) {
    & $keytool -genkeypair -v -keystore $ks -alias braingym `
        -keyalg RSA -keysize 2048 -validity 10000 `
        -storepass:env BRAIN_GYM_KEYSTORE_PASSWORD `
        -keypass:env BRAIN_GYM_RESOLVED_KEY_PASSWORD `
        -dname "CN=Brain Gym, OU=Development, O=Brain Gym, C=SG" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "keystore creation failed" }
    Write-Host "      created signing keystore: braingym.keystore" -ForegroundColor DarkGray
}

$apk = Join-Path $outDir "BrainGym.apk"
$staged = Join-Path $workDir "BrainGym.apk"
& $apksign sign --ks $ks --ks-key-alias braingym `
    --ks-pass env:BRAIN_GYM_KEYSTORE_PASSWORD `
    --key-pass env:BRAIN_GYM_RESOLVED_KEY_PASSWORD `
    --out $staged "$workDir\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw "apksigner sign failed" }

& $apksign verify --print-certs $staged | Out-Null
if ($LASTEXITCODE -ne 0) { throw "apk verification failed" }

# Only now replace the previous artifact.
Move-Item $staged $apk -Force
if (Test-Path "$staged.idsig") { Move-Item "$staged.idsig" "$apk.idsig" -Force }

$sizeKb = [math]::Round((Get-Item $apk).Length / 1KB, 1)
Write-Host "[7/7] signed + verified" -ForegroundColor Green
Write-Host ""
Write-Host "APK ready: $apk  ($sizeKb KB)" -ForegroundColor Yellow
