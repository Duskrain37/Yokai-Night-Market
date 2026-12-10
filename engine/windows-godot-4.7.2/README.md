# Windows 导出模板

妖怪夜市 PC v0.8.0 使用 Godot 4.7.2 stable（`ed1daf0bf001b61586d9930840f2f1394092c079`）。
`patch_texture_queue.py` 让异步创建和更新 2D 纹理的请求持有自己的图像快照。渲染线程拿到的是提交时的像素，主线程可以继续绘制字形图集。同步上传沿用 Godot 原来的路径。[Godot #126109](https://github.com/godotengine/godot/issues/126109)

## 重建

在 Windows 上安装 PowerShell 7 和 Python 3.11 或更新版，从仓库根目录运行下列命令。脚本校验官方 Godot 源码和 LLVM-MinGW 压缩包的 SHA-256，再解压和编译。命令也会校验 SCons 4.10.1 的安装包。

```powershell
$recipe = 'engine/windows-godot-4.7.2'
$wheel = Join-Path $recipe 'scons-4.10.1-py3-none-any.whl'
$wheelUrl = 'https://files.pythonhosted.org/packages/ce/bf/931fb9fbb87234c32b8b1b1c15fba23472a10777c12043336675633809a7/scons-4.10.1-py3-none-any.whl'
$wheelHash = 'bd9d1c52f908d874eba92a8c0c0a8dcf2ed9f3b88ab956d0fce1da479c4e7126'

python "$recipe/fetch_toolchain.py" source
if ($LASTEXITCODE -ne 0) { throw 'Godot 源码下载失败' }
python "$recipe/fetch_toolchain.py" llvm
if ($LASTEXITCODE -ne 0) { throw 'LLVM-MinGW 下载失败' }
Invoke-WebRequest -Uri $wheelUrl -OutFile $wheel
if ((Get-FileHash -LiteralPath $wheel -Algorithm SHA256).Hash -ne $wheelHash) {
    throw 'SCons 安装包摘要不一致'
}
python -m pip install --no-index --no-deps --target "$recipe/python_packages" $wheel
if ($LASTEXITCODE -ne 0) { throw 'SCons 安装失败' }
pwsh -NoProfile -File "$recipe/build_template.ps1" -Jobs 8 -ShippingCli
if ($LASTEXITCODE -ne 0) { throw 'Windows 导出模板构建失败' }

$parent = Split-Path -Parent (Get-Location).Path
$templates = Join-Path $parent 'tmp/godot-tools/templates'
$template = "$recipe/godot-4.7.2-stable/bin/godot.windows.template_release.x86_64.llvm.exe"
New-Item -ItemType Directory -Path $templates -Force | Out-Null
Copy-Item -LiteralPath $template -Destination (Join-Path $templates 'windows_release_x86_64_nightmarket.exe')
```

`-ShippingCli` 保留 Windows 发行模板对外部项目和脚本路径的原有约束。默认构建 Windows x64 的 OpenGL Compatibility 模板。
`godot/export_presets.cfg` 的 Windows Desktop 预设会从相对 `godot/` 目录的 `../../tmp/godot-tools/templates/windows_release_x86_64_nightmarket.exe` 读取它。安装完成后可按项目原有流程导出 Windows 版。

## 许可

本目录保留来自官方源码归档的 Godot MIT 许可、贡献者名单和第三方组件声明，也列出构建使用的 LLVM-MinGW 及其 Windows 运行库许可。[Godot 许可](LICENSE.txt) · [Godot 贡献者](AUTHORS.md) · [Godot 第三方组件](COPYRIGHT.txt) · [LLVM-MinGW](LLVM-MINGW-LICENSE.txt) · [MinGW-w64](COPYING.MinGW-w64.txt) · [MinGW-w64 运行库](COPYING.MinGW-w64-runtime.txt) · [winpthreads](COPYING.winpthreads.txt)
