param(
    [ValidateRange(1, 32)][int]$Jobs = 8,
    [switch]$IncludeVulkan,
    [switch]$TestOverrides,
    [switch]$ShippingCli,
    [switch]$ConfigureOnly
)
$ErrorActionPreference = 'Stop'
$toolRoot = Join-Path $PSScriptRoot 'llvm-mingw-20261202-ucrt-x86_64'
$engineRoot = Join-Path $PSScriptRoot 'godot-4.7.2-stable'
$packages = Join-Path $PSScriptRoot 'python_packages'
$sourceArchive = Join-Path $PSScriptRoot 'godot-4.7.2-stable.tar.xz'
$llvmArchive = Join-Path $PSScriptRoot 'llvm-mingw-20261202-ucrt-x86_64.zip'
$sourceHash = 'A18CE0CCEC3ECC40B0DD6C4F5132CA934E9FB7C2979717940FF32AEE1EB35481'
$llvmHash = '89853CEEAE5863C9E69B13576D0DA910B586AFF5B250A3A4C2951CD71B497158'
if ((Get-FileHash -LiteralPath $sourceArchive -Algorithm SHA256).Hash -ne $sourceHash) {
    throw 'Unexpected Godot source archive.'
}
if ((Get-FileHash -LiteralPath $llvmArchive -Algorithm SHA256).Hash -ne $llvmHash) {
    throw 'Unexpected LLVM-MinGW archive.'
}
[Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
if (-not (Test-Path -LiteralPath (Join-Path $engineRoot 'SConstruct'))) {
    & tar.exe -xf $sourceArchive -C $PSScriptRoot
    if ($LASTEXITCODE -ne 0) { throw 'Godot source extraction failed.' }
}
if (-not (Test-Path -LiteralPath (Join-Path $toolRoot 'bin/clang.exe'))) {
    & tar.exe -xf $llvmArchive -C $PSScriptRoot
    if ($LASTEXITCODE -ne 0) { throw 'LLVM-MinGW extraction failed.' }
}
$env:Path = "$(Join-Path $toolRoot 'bin');$env:Path"
$env:MINGW_PREFIX = $toolRoot
$env:PYTHONPATH = $packages
& python (Join-Path $PSScriptRoot 'patch_texture_queue.py') $engineRoot
if ($LASTEXITCODE -ne 0) { throw 'The texture queue patch did not apply.' }
$cliMode = if ($ShippingCli) { 'shipping' } else { 'test' }
& python (Join-Path $PSScriptRoot 'strip_cli_overrides.py') $engineRoot $cliMode
if ($LASTEXITCODE -ne 0) { throw 'The CLI override mode was not configured.' }
& (Join-Path $toolRoot 'bin/clang.exe') --version
if ($LASTEXITCODE -ne 0) { throw 'The portable compiler could not start.' }
& python -c "import SCons; print('SCons', SCons.__version__)"
if ($LASTEXITCODE -ne 0) { throw 'The portable SCons installation could not start.' }
$buildFlags = @(
    'platform=windows', 'target=template_release', 'arch=x86_64',
    'use_mingw=yes', 'use_llvm=yes', 'production=yes', 'optimize=speed',
    'lto=none', 'debug_symbols=no',
    'd3d12=no', 'angle=no', 'accesskit=no', 'winrt=no'
)
if (-not $IncludeVulkan) { $buildFlags += 'vulkan=no' }
if ($TestOverrides -or $ShippingCli) { $buildFlags += 'disable_path_overrides=no' }
if ($ConfigureOnly) { $buildFlags += '-n'; $buildFlags += 'bin/godot.windows.template_release.x86_64.llvm.exe' }
Push-Location -LiteralPath $engineRoot
try {
    & python -c "import SCons.Script; SCons.Script.main()" "-j$Jobs" @buildFlags
    if ($LASTEXITCODE -ne 0) { throw 'Godot Windows template build did not complete.' }
} finally {
    Pop-Location
}
