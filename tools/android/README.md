# 星屿守望 · Android 横屏试玩

用 Godot 4.3 stable 和对应版本的导出模板。在编辑器设置中配置 OpenJDK 17 与 Android SDK，安装 Android 34 平台和构建工具。完整配置见 [Godot 4.3 安卓导出指南](https://docs.godotengine.org/en/4.3/tutorials/export/exporting_for_android.html)。

## 打包

在仓库根目录运行下列命令。脚本将工程复制到临时目录，使用同目录下的 `preview.cfg`，保留原有导出设置。目标文件须为新路径。

```sh
python3 tools/android/build.py builds/island-debug.apk
```

默认使用本机调试签名。可用 `--godot` 指定编辑器可执行文件。构建自行签名的试玩包时，在本地构建环境设置 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER` 和 `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`，再运行下列命令。请将签名文件和口令保留在工程外。

```sh
python3 tools/android/build.py --release builds/island-preview.apk
apksigner verify --verbose builds/island-preview.apk
zipalign -c 4 builds/island-preview.apk
```

试玩包使用 `org.dawnandbastion.preview`，仅包含 `arm64-v8a`，不请求联网权限。更换签名后不能直接覆盖安装同包名应用。移除旧版本会清除本地进度。引擎与第三方组件声明位于 [godot/notices](../../godot/notices/)。

## 触屏试玩

- 0.1.2-preview.3 延续横屏全屏显示，海图、战斗和图鉴的交互区单独避开挖孔。用同一签名覆盖安装即可保留进度。
- 点路边金色台座建塔，点「种田」再选草地。左上角关名打开海图，长按岛屿能先看规则。
- 在「星屿远征」「旋转守路」或「特别挑战」左右拖动海图，松手滑行，按住停下。也可拖动左下角的航线快速定位，切换实景与路线时保留位置。
- 在「特别挑战」向左滑到「追光」，或点左下航线右端的「追光」。先去雾灯浅湾，在 1 号建棱光塔，3、4 号建箭塔。金色光环还在时，转动视角让另一方向的光带照到同一只敌人，可以多造成一次伤害。
- 单指横拖转向，上滑俯看，双指缩放。在有星陨雷击的关卡入夜后点雷击图标，按住拖动瞄准，松手施放。
- 顶部暂停键或安卓返回键可暂停战斗。返回键优先收起图鉴、地图或当前操作。切换到后台时，进行中的夜战暂停。
- 关卡星级、无尽纪录和音乐偏好保存在本机。离开应用前请先完成当前战局。

## 横屏回归

在仓库根目录运行以下测试，分别检查横屏左右挖孔、海图拖动与选岛、安卓返回键和暂停恢复。

```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/fullscreen.gd
godot --headless --path godot --fixed-fps 60 --script res://tests/voyage.gd
godot --headless --path godot --fixed-fps 60 --script res://tests/android_navigation.gd
godot --headless --path godot --fixed-fps 60 --script res://tests/prism.gd
```
