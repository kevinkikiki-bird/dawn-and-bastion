# 从关卡烘焙海图

实景由 [bake_islands.gd](./bake_islands.gd) 在单独的正交视口中生成。它直接实例化游戏场景，隐藏界面和只在特定视角生效的桥缝补片，按真实海平面对水上部分取透明轮廓。游戏加载的是宽 704 像素、保留比例的 PNG。只有切换到路线图才需要实时绘制路网，两种视图共用 [island_views.gd](../godot/ui/dawn/island_views.gd) 中的方位角。

## 检查已入库的实景

在仓库根目录运行，以下命令中的 `godot` 指 Godot 4.3。首次导入会生成脚本类缓存。校验不需要显示器。

```sh
godot --headless --path godot --import
godot --headless --path godot -s "$PWD/tools/bake_islands.gd" -- "$PWD/godot/ui/islands" --verify
```

清单比较 PNG 校验值、取景参数、解析后的路网、塔座、滑轨及用到的美术脚本。它能发现已知输入发生的变化。光照在不同硬件上的细微偏差仍需目视检查。若加入新的美术构建器，请在 `_source_hash` 中补充它。

## 更新贴图

保留当前工程内的整套图片及 `.import`。海图会预加载它们。以下命令在临时目录准备全量结果，使用 Vulkan 和 Mobile 渲染器。

```sh
set -e
out=$(mktemp -d)
godot --path godot --rendering-driver vulkan --rendering-method mobile \
  --resolution 960x540 --audio-driver Dummy --fixed-fps 60 \
  -s "$PWD/tools/bake_islands.gd" -- "$out"
godot --headless --path godot -s "$PWD/tools/bake_islands.gd" -- "$out" --verify
cp "$out"/island_*.png "$out/manifest.json" godot/ui/islands/
godot --headless --path godot --import
godot --path godot --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 -s res://tests/voyage.gd
```

局部更新时，先把现有 PNG 和 `manifest.json` 复制到临时目录，在烘焙命令末尾追加编号，如 `109 202`。完整校验会提示还有哪些旧图未更新。202 使用 109 的路网和自己的美术。共享几何变更时两张图都需要更新。

新关还需在 `campaign_stage.gd` 中加入分组，为 `island_views.gd` 添加取景角，同步更新 `voyage.gd` 的图标、文字及对应测试。先生成 PNG 并导入。海图按当前页的关卡编号加载缩略图，翻页和关闭时释放不再展示的图片。路线图会单独检查入口、建塔点、青色轨端及金色桥口，避免把断桥画成一段实体道路。

## 横屏选关验收

手持设备沿用 `SCREEN_SENSOR_LANDSCAPE`，允许左右翻转。桌面无头测试以五种横屏尺寸遍历全部入口。用图形窗口复核时，在仓库根目录运行下列命令。

```sh
set -e
godot --headless --path godot --fixed-fps 60 -s res://tests/voyage.gd
for size in 640x360 844x390 1024x768 1280x720 1560x720 1600x900
do
  godot --path godot --resolution "$size" --audio-driver Dummy --fixed-fps 60 -s res://tests/voyage.gd
done
```

在特别挑战的左下方点「追光」或拖到右端，依次确认 205、206、207 的实景、路线与实际地图相符。尤其检查 206 的双滑轨和 207 的两道错层桥口。

在 640×360 窗口检查顶部标签、音乐、翻页和出发按钮的触控范围，最短边至少 44 像素。首次打开海图应显示与输入设备相符的提示。轻点直接进岛，横拖可连续浏览，按住 0.4 秒后松手保留选中状态，原战斗仍暂停。切到路线图、换组或返回原岛后，检查下一次按下和松手只执行一次。桌面模拟触摸不能验证手机缺口、系统边缘手势或发热表现。
